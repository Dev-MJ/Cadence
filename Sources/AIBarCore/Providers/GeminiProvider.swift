import Foundation

public final class GeminiProvider: ProviderClient, Sendable {
    public let provider: AIProvider = .gemini
    private let http: any HTTPTransport

    private static let loadCodeAssistURL = URL(string: "https://cloudcode-pa.googleapis.com/v1internal:loadCodeAssist")!
    private static let retrieveQuotaURL = URL(string: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota")!
    private static let oauthTokenURL = URL(string: "https://oauth2.googleapis.com/token")!
    private static let webGraphQLBase = "https://gemini.google.com"

    public init(http: any HTTPTransport = URLSessionHTTPClient.shared) {
        self.http = http
    }

    public func fetchUsage(for account: AccountConfig, secret: String?) async throws -> UsageSnapshot {
        switch account.auth.kind {
        case .demo:
            return DemoSnapshotFactory.snapshot(for: account)
        case .sessionCookie:
            let cookie = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cookie.isEmpty else {
                throw ProviderError.missingCredentials("Gemini web Cookie header is required.")
            }
            return try await fetchGeminiWeb(account: account, cookieHeader: cookie)
        case .adminOrAPIKey:
            let apiKey = (secret ?? ProcessInfo.processInfo.environment["GEMINI_API_KEY"] ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !apiKey.isEmpty else {
                throw ProviderError.missingCredentials("Gemini API key is required.")
            }
            return try await fetchGeminiAPIKeyStatus(account: account, apiKey: apiKey)
        case .oauthToken:
            let token = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else {
                throw ProviderError.missingCredentials("Google OAuth access token is required.")
            }
            return try await fetchCodeAssistQuota(account: account, accessToken: token, emailHint: nil, source: "OAuth Token")
        case .customProfilePath:
            let dir = account.auth.profilePath ?? "~/.gemini"
            let creds = try await loadAndRefreshOAuthCreds(directory: dir)
            return try await fetchCodeAssistQuota(account: account, accessToken: creds.accessToken, emailHint: creds.email, source: "Profile OAuth")
        case .localAuto:
            if let creds = try? await loadAndRefreshOAuthCreds(directory: "~/.gemini") {
                return try await fetchCodeAssistQuota(account: account, accessToken: creds.accessToken, emailHint: creds.email, source: "Gemini CLI OAuth")
            }
            if let apiKey = ProcessInfo.processInfo.environment["GEMINI_API_KEY"], !apiKey.isEmpty {
                return try await fetchGeminiAPIKeyStatus(account: account, apiKey: apiKey)
            }
            throw ProviderError.missingCredentials("No ~/.gemini/oauth_creds.json found. Sign in with `gemini` CLI or add an OAuth token / Web Cookie / API key.")
        }
    }

    // MARK: - Local OAuth Creds & Refresh

    public struct GeminiOAuthCreds: Sendable {
        public var accessToken: String
        public var refreshToken: String?
        public var expiryDate: Date?
        public var email: String?
    }

    public static func readOAuthCreds(directory: String) throws -> GeminiOAuthCreds {
        let dirURL = URL(fileURLWithPath: ParsingHelpers.expandTilde(directory), isDirectory: true)
        let credsURL = dirURL.appendingPathComponent("oauth_creds.json")
        guard let data = try? Data(contentsOf: credsURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accessToken = json["access_token"] as? String, !accessToken.isEmpty else {
            throw ProviderError.missingCredentials("Could not read Gemini OAuth credentials at \(credsURL.path).")
        }
        let refreshToken = json["refresh_token"] as? String
        let expiryDate = ParsingHelpers.parseISO8601(json["expiry_date"])
        var email: String?
        if let idToken = json["id_token"] as? String,
           let claims = ParsingHelpers.decodeJWTClaims(idToken) {
            email = claims["email"] as? String
        }
        return GeminiOAuthCreds(accessToken: accessToken, refreshToken: refreshToken, expiryDate: expiryDate, email: email)
    }

    private func loadAndRefreshOAuthCreds(directory: String) async throws -> GeminiOAuthCreds {
        var creds = try Self.readOAuthCreds(directory: directory)
        if let expiry = creds.expiryDate, expiry.timeIntervalSinceNow < 120,
           let refresh = creds.refreshToken, !refresh.isEmpty,
           let clientPair = Self.discoverGeminiCLIOAuthClient() {
            if let renewed = try? await refreshOAuthToken(refreshToken: refresh, clientId: clientPair.id, clientSecret: clientPair.secret) {
                creds.accessToken = renewed
            }
        }
        return creds
    }

    private func refreshOAuthToken(refreshToken: String, clientId: String, clientSecret: String) async throws -> String {
        var req = URLRequest(url: Self.oauthTokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "client_secret", value: clientSecret),
            URLQueryItem(name: "refresh_token", value: refreshToken),
            URLQueryItem(name: "grant_type", value: "refresh_token")
        ]
        req.httpBody = components.percentEncodedQuery?.data(using: .utf8)
        let res = try await http.send(req)
        guard (200..<300).contains(res.statusCode),
              let json = try? JSONSerialization.jsonObject(with: res.body) as? [String: Any],
              let accessToken = json["access_token"] as? String, !accessToken.isEmpty else {
            throw ProviderError.unauthorized("Failed to refresh Gemini OAuth token.")
        }
        return accessToken
    }

    public static func discoverGeminiCLIOAuthClient() -> (id: String, secret: String)? {
        let env = ProcessInfo.processInfo.environment
        if let id = env["GEMINI_OAUTH_CLIENT_ID"], let secret = env["GEMINI_OAUTH_CLIENT_SECRET"],
           !id.isEmpty, !secret.isEmpty {
            return (id, secret)
        }
        let candidatePaths = [
            env["GEMINI_OAUTH2_JS_PATH"],
            "/opt/homebrew/opt/gemini-cli/libexec/lib/node_modules/@google/gemini-cli/node_modules/@google/gemini-cli-core/dist/src/code_assist/oauth2.js",
            "/usr/local/opt/gemini-cli/libexec/lib/node_modules/@google/gemini-cli/node_modules/@google/gemini-cli-core/dist/src/code_assist/oauth2.js"
        ].compactMap { $0 }

        for path in candidatePaths {
            guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            if let id = firstRegexMatch(in: content, pattern: #"OAUTH_CLIENT_ID\s*=\s*['"]([^'"]+)['"]"#),
               let secret = firstRegexMatch(in: content, pattern: #"OAUTH_CLIENT_SECRET\s*=\s*['"]([^'"]+)['"]"#) {
                return (id, secret)
            }
        }
        return nil
    }

    private static func firstRegexMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 2,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    // MARK: - Cloud Code Assist Quota API

    private func fetchCodeAssistQuota(
        account: AccountConfig,
        accessToken: String,
        emailHint: String?,
        source: String
    ) async throws -> UsageSnapshot {
        // 1. Discover project & tier via loadCodeAssist
        var loadReq = URLRequest(url: Self.loadCodeAssistURL)
        loadReq.httpMethod = "POST"
        loadReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        loadReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        loadReq.httpBody = try JSONSerialization.data(withJSONObject: [
            "metadata": ["ideType": "GEMINI_CLI", "pluginType": "GEMINI"]
        ])

        var projectId: String? = account.auth.scopeIdentifier
        var detectedPlan: PlanTier?
        var detectedPlanRaw: String?

        if let loadRes = try? await http.send(loadReq) {
            if loadRes.statusCode == 401 || loadRes.statusCode == 403 {
                throw ProviderError.unauthorized("Gemini OAuth token expired (HTTP \(loadRes.statusCode)). Run `gemini` to re-authenticate.")
            }
            if (200..<300).contains(loadRes.statusCode),
               let loadJSON = try? JSONSerialization.jsonObject(with: loadRes.body) as? [String: Any] {
                if projectId == nil {
                    projectId = loadJSON["cloudaicompanionProject"] as? String
                }
                let tierObj = loadJSON["currentTier"] as? [String: Any]
                let tierId = (tierObj?["id"] as? String) ?? (loadJSON["tier"] as? String)
                let tierName = tierObj?["name"] as? String
                (detectedPlan, detectedPlanRaw) = Self.detectTier(tierId: tierId, tierName: tierName)
            }
        }

        // 2. Fetch quota buckets
        var quotaReq = URLRequest(url: Self.retrieveQuotaURL)
        quotaReq.httpMethod = "POST"
        quotaReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        quotaReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let bodyObj: [String: Any] = projectId.map { ["project": $0] } ?? [:]
        quotaReq.httpBody = try JSONSerialization.data(withJSONObject: bodyObj)

        let quotaRes = try await http.send(quotaReq)
        if quotaRes.statusCode == 401 || quotaRes.statusCode == 403 {
            throw ProviderError.unauthorized("Gemini quota API rejected token (HTTP \(quotaRes.statusCode)).")
        }
        guard (200..<300).contains(quotaRes.statusCode) else {
            throw ProviderError.httpStatus(quotaRes.statusCode, "Gemini retrieveUserQuota failed.")
        }

        return try Self.parseQuotaResponse(
            data: quotaRes.body,
            accountId: account.id,
            plan: detectedPlan,
            planRaw: detectedPlanRaw,
            email: emailHint,
            project: projectId,
            source: source
        )
    }

    public static func detectTier(tierId: String?, tierName: String?) -> (PlanTier?, String?) {
        let combined = "\(tierId ?? "") \(tierName ?? "")".lowercased()
        if combined.contains("ultra") { return (.geminiAIUltra, "AI Ultra") }
        if combined.contains("enterprise") { return (.geminiCodeAssistEnterprise, "Code Assist Ent") }
        if combined.contains("standard") { return (.geminiCodeAssistStandard, "Code Assist Std") }
        if combined.contains("workspace") { return (.geminiWorkspace, "Workspace") }
        if combined.contains("pro") || combined.contains("paid") { return (.geminiAIPro, "AI Pro") }
        if combined.contains("free") || combined.contains("legacy") { return (.geminiFree, "Free") }
        if let tierName, !tierName.isEmpty { return (nil, tierName) }
        return (nil, nil)
    }

    public static func parseQuotaResponse(
        data: Data,
        accountId: UUID,
        plan: PlanTier?,
        planRaw: String?,
        email: String?,
        project: String?,
        source: String,
        now: Date = Date()
    ) throws -> UsageSnapshot {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderError.parseError("Invalid Gemini quota JSON.")
        }

        var windows: [UsageWindow] = []
        if let buckets = json["buckets"] as? [[String: Any]] {
            // Group by model family (Pro vs Flash vs Other), picking lowest remaining fraction per family
            var grouped: [String: (label: String, remaining: Double, resetAt: Date?)] = [:]
            for bucket in buckets {
                let modelId = (bucket["modelId"] as? String) ?? "gemini"
                guard let remainingFraction = ParsingHelpers.doubleValue(bucket["remainingFraction"]) else { continue }
                let resetAt = ParsingHelpers.parseISO8601(bucket["resetTime"])
                let lower = modelId.lowercased()
                let familyKey: String
                let familyLabel: String
                if lower.contains("pro") {
                    familyKey = "gemini_pro"
                    familyLabel = "Gemini Pro"
                } else if lower.contains("flash") {
                    familyKey = "gemini_flash"
                    familyLabel = "Gemini Flash"
                } else {
                    familyKey = "gemini_\(lower)"
                    familyLabel = modelId
                }
                if let existing = grouped[familyKey] {
                    if remainingFraction < existing.remaining {
                        grouped[familyKey] = (familyLabel, remainingFraction, resetAt ?? existing.resetAt)
                    }
                } else {
                    grouped[familyKey] = (familyLabel, remainingFraction, resetAt)
                }
            }

            let orderedKeys = grouped.keys.sorted { a, b in
                if a == "gemini_pro" { return true }
                if b == "gemini_pro" { return false }
                if a == "gemini_flash" { return true }
                if b == "gemini_flash" { return false }
                return a < b
            }

            for (idx, key) in orderedKeys.enumerated() {
                guard let entry = grouped[key] else { continue }
                let usedPct = max(0, min(100, (1.0 - entry.remaining) * 100.0))
                windows.append(UsageWindow(
                    id: key,
                    kind: idx == 0 ? .session5h : .modelScoped,
                    label: entry.label,
                    usedPercent: usedPct,
                    resetsAt: entry.resetAt,
                    windowDurationSeconds: 24 * 3600
                ))
            }
        }

        return UsageSnapshot(
            accountId: accountId,
            provider: .gemini,
            detectedPlan: plan,
            detectedPlanRaw: planRaw,
            accountEmail: email,
            organizationName: project,
            sourceDescription: source,
            windows: windows,
            fetchedAt: now,
            health: .ok
        )
    }

    // MARK: - Gemini Web App (`gemini.google.com/usage`)

    private func fetchGeminiWeb(account: AccountConfig, cookieHeader: String) async throws -> UsageSnapshot {
        let prefixes: [String]
        if let rawSlot = account.auth.scopeIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !rawSlot.isEmpty {
            let digits = rawSlot.replacingOccurrences(of: "/u/", with: "")
            prefixes = ["/u/\(digits)"]
        } else {
            prefixes = ["", "/u/1", "/u/2", "/u/3"]
        }

        let signature = "2/5lDNmBrHIZkSoin7wYb4bP/STTnKMgWgTsrorauoKeg="
        let variables = #"{"g1Request":{"entrypoints":["GEMINI_USAGE_SETTINGS_UPGRADE_BANNER"]},"workspaceRequest":{"recommendationsForSurfaceRequests":[]},"includeUsageLimits":true}"#
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_.!~*'()"))
        let encodedSig = signature.addingPercentEncoding(withAllowedCharacters: allowed) ?? signature
        let encodedVars = variables.addingPercentEncoding(withAllowedCharacters: allowed) ?? variables
        var lastError: Error = ProviderError.parseError("No readable Gemini web usage account found.")

        for prefix in prefixes {
            let urlString = "\(Self.webGraphQLBase)\(prefix)/_/BardChatUi/graphql/schemas/GEMINI_WEB_GRAPHQL/executeQuery?query_signature=\(encodedSig)&variables=\(encodedVars)"
            guard let url = URL(string: urlString) else { continue }

            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("https://gemini.google.com/usage", forHTTPHeaderField: "Referer")
            req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Safari/605.1.15", forHTTPHeaderField: "User-Agent")

            let res = try await http.send(req)
            if res.statusCode == 401 || res.statusCode == 403 {
                throw ProviderError.unauthorized("Gemini web session expired (HTTP \(res.statusCode)).")
            }
            if res.statusCode == 429 {
                throw ProviderError.rateLimited("Gemini web usage rate-limited (HTTP 429).")
            }
            guard (200..<300).contains(res.statusCode) else {
                let snippet = String(data: res.body.prefix(160), encoding: .utf8)?
                    .replacingOccurrences(of: "\n", with: " ") ?? ""
                lastError = ProviderError.httpStatus(res.statusCode, "Gemini web usage query failed. \(snippet)")
                continue
            }

            let bodyText = String(data: res.body, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if bodyText.hasPrefix("<") {
                throw ProviderError.unauthorized("Gemini web session redirected to login. Please sign in again.")
            }

            do {
                return try Self.parseGeminiWebResponse(data: res.body, accountId: account.id)
            } catch {
                lastError = error
                continue
            }
        }

        throw lastError
    }

    public static func parseGeminiWebResponse(data: Data, accountId: UUID, now: Date = Date()) throws -> UsageSnapshot {
        // Strip Google anti-XSSI prefix `)]}'` if present
        var rawText = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if rawText.hasPrefix(")]}'") {
            rawText = String(rawText.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let cleanData = rawText.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: cleanData) else {
            throw ProviderError.parseError("Invalid Gemini web GraphQL response.")
        }

        // Google GraphQL executeQuery returns an array of deferred response chunks; also accept a single object
        let entries: [[String: Any]]
        if let arr = parsed as? [[String: Any]] {
            entries = arr
        } else if let obj = parsed as? [String: Any] {
            entries = [obj]
        } else {
            throw ProviderError.parseError("Unexpected Gemini web GraphQL payload shape.")
        }

        func extractUsageInfo(from entry: [String: Any]) -> (viewer: [String: Any], usageInfo: [String: Any])? {
            guard let dataObj = entry["data"] as? [String: Any],
                  let viewer = dataObj["viewer"] as? [String: Any] else { return nil }
            if let limits = viewer["if_can_see_usage_limits"] as? [String: Any],
               let rpcs = limits["rpcs"] as? [String: Any],
               let usage = rpcs["getUsageInfo"] as? [String: Any] {
                return (viewer, usage)
            }
            if let rpcs = viewer["rpcs"] as? [String: Any],
               let usage = rpcs["getUsageInfo"] as? [String: Any] {
                return (viewer, usage)
            }
            return nil
        }

        guard let matched = entries.compactMap(extractUsageInfo(from:)).first else {
            throw ProviderError.parseError("Gemini web usage limits unavailable for this account slot.")
        }

        let viewer = matched.viewer
        let usageInfo = matched.usageInfo
        let pools = usageInfo["pools"] as? [[String: Any]] ?? []

        var windows: [UsageWindow] = []
        for pool in pools {
            let poolType = (pool["poolType"] as? String) ?? (pool["type"] as? String) ?? ""
            guard let frac = ParsingHelpers.doubleValue(pool["percentageUsed"]) else { continue }
            let pct = frac <= 1.0 ? frac * 100.0 : frac
            let gxu = pool["gxu"] as? [String: Any]
            let resetAt = ParsingHelpers.parseISO8601(gxu?["windowRefreshesAt"] ?? pool["windowRefreshesAt"])

            if poolType.contains("FIVE_HOURLY") {
                windows.append(UsageWindow(id: "web_5h", kind: .session5h, label: "5h Window", usedPercent: pct, resetsAt: resetAt, windowDurationSeconds: 5 * 3600))
            } else if poolType.contains("WEEKLY") {
                windows.append(UsageWindow(id: "web_weekly", kind: .weekly7d, label: "7d Weekly", usedPercent: pct, resetsAt: resetAt, windowDurationSeconds: 7 * 86400))
            }
        }

        let tierText = (usageInfo["subscriptionTier"] as? String) ?? (viewer["tier"] as? String)
        let (plan, planRaw) = detectTier(tierId: tierText, tierName: tierText)

        return UsageSnapshot(
            accountId: accountId,
            provider: .gemini,
            detectedPlan: plan,
            detectedPlanRaw: planRaw,
            sourceDescription: "Gemini Web",
            windows: windows,
            fetchedAt: now,
            health: .ok
        )
    }

    // MARK: - Gemini API Key Check

    private func fetchGeminiAPIKeyStatus(account: AccountConfig, apiKey: String) async throws -> UsageSnapshot {
        var comps = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models")!
        comps.queryItems = [
            URLQueryItem(name: "pageSize", value: "1"),
            URLQueryItem(name: "key", value: apiKey)
        ]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        let res = try await http.send(req)
        if res.statusCode == 400 || res.statusCode == 401 || res.statusCode == 403 {
            throw ProviderError.unauthorized("Gemini API key invalid or restricted (HTTP \(res.statusCode)).")
        }
        guard (200..<300).contains(res.statusCode) else {
            throw ProviderError.httpStatus(res.statusCode, "Gemini API check failed.")
        }

        let budget = account.auth.monthlyBudgetUSD
        return UsageSnapshot(
            accountId: account.id,
            provider: .gemini,
            detectedPlan: .geminiAPI,
            sourceDescription: "Gemini API Key",
            windows: [
                UsageWindow(
                    id: "gemini_api_active",
                    kind: .apiSpend,
                    label: "API Key Active",
                    usedPercent: 0,
                    detailText: budget.map { String(format: "Budget: $%.0f/mo", $0) } ?? "Connected"
                )
            ],
            fetchedAt: Date(),
            health: .ok
        )
    }
}
