import Foundation

public final class CodexProvider: ProviderClient, Sendable {
    public let provider: AIProvider = .codex
    private let http: any HTTPTransport

    public init(http: any HTTPTransport = URLSessionHTTPClient.shared) {
        self.http = http
    }

    public func fetchUsage(for account: AccountConfig, secret: String?) async throws -> UsageSnapshot {
        switch account.auth.kind {
        case .demo:
            return DemoSnapshotFactory.snapshot(for: account)
        case .adminOrAPIKey:
            let key = (secret ?? ProcessInfo.processInfo.environment["OPENAI_ADMIN_KEY"] ?? ProcessInfo.processInfo.environment["OPENAI_API_KEY"] ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                throw ProviderError.missingCredentials("OpenAI Admin API key (sk-admin-...) or API key is required.")
            }
            return try await fetchOpenAIAPI(account: account, apiKey: key)
        case .oauthToken:
            let token = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else {
                throw ProviderError.missingCredentials("Codex OAuth access token is required.")
            }
            return try await fetchWhamUsage(
                account: account,
                accessToken: token,
                accountHeaderId: account.auth.scopeIdentifier,
                baseURLOverride: account.auth.customBaseURL,
                emailHint: nil,
                source: "OAuth Token"
            )
        case .sessionCookie:
            let cookie = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cookie.isEmpty else {
                throw ProviderError.missingCredentials("ChatGPT web session cookie is required.")
            }
            return try await fetchWhamWithCookie(account: account, cookieHeader: cookie)
        case .customProfilePath:
            let home = account.auth.profilePath ?? "~/.codex"
            let creds = try Self.readAuthJSON(directory: home)
            let baseOverride = account.auth.customBaseURL ?? Self.readBaseURLOverride(directory: home)
            return try await fetchWhamUsage(
                account: account,
                accessToken: creds.accessToken,
                accountHeaderId: account.auth.scopeIdentifier ?? creds.accountId,
                baseURLOverride: baseOverride,
                emailHint: creds.email,
                source: "Profile OAuth"
            )
        case .localAuto:
            let defaultHome = ProcessInfo.processInfo.environment["CODEX_HOME"] ?? "~/.codex"
            if let creds = try? Self.readAuthJSON(directory: defaultHome) {
                let baseOverride = account.auth.customBaseURL ?? Self.readBaseURLOverride(directory: defaultHome)
                return try await fetchWhamUsage(
                    account: account,
                    accessToken: creds.accessToken,
                    accountHeaderId: account.auth.scopeIdentifier ?? creds.accountId,
                    baseURLOverride: baseOverride,
                    emailHint: creds.email,
                    source: "Codex CLI OAuth"
                )
            }
            if let adminKey = ProcessInfo.processInfo.environment["OPENAI_ADMIN_KEY"], !adminKey.isEmpty {
                return try await fetchOpenAIAPI(account: account, apiKey: adminKey)
            }
            throw ProviderError.missingCredentials("No ~/.codex/auth.json found. Run `codex login` or add an OAuth token / OpenAI Admin API key.")
        }
    }

    // MARK: - Local Codex Auth File Reading

    public struct CodexAuthCredentials: Sendable {
        public var accessToken: String
        public var accountId: String?
        public var email: String?
    }

    public static func readAuthJSON(directory: String) throws -> CodexAuthCredentials {
        let dirURL = URL(fileURLWithPath: ParsingHelpers.expandTilde(directory), isDirectory: true)
        let authURL = dirURL.appendingPathComponent("auth.json")
        guard let data = try? Data(contentsOf: authURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderError.missingCredentials("Could not read \(authURL.path).")
        }

        let tokens = json["tokens"] as? [String: Any]
        guard let accessToken = (tokens?["access_token"] as? String) ?? (json["access_token"] as? String),
              !accessToken.isEmpty else {
            throw ProviderError.missingCredentials("No OAuth access_token in \(authURL.path).")
        }

        var accountId = tokens?["account_id"] as? String
        var email: String?
        if let idToken = tokens?["id_token"] as? String,
           let claims = ParsingHelpers.decodeJWTClaims(idToken) {
            email = claims["email"] as? String
            if accountId == nil,
               let authClaim = claims["https://api.openai.com/auth"] as? [String: Any] {
                accountId = authClaim["chatgpt_account_id"] as? String
            }
        }
        return CodexAuthCredentials(accessToken: accessToken, accountId: accountId, email: email)
    }

    public static func readBaseURLOverride(directory: String) -> String? {
        let configURL = URL(fileURLWithPath: ParsingHelpers.expandTilde(directory), isDirectory: true)
            .appendingPathComponent("config.toml")
        guard let text = try? String(contentsOf: configURL, encoding: .utf8) else { return nil }
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            if line.hasPrefix("[") { break } // root-only setting per Codex spec
            if line.hasPrefix("chatgpt_base_url") {
                let parts = line.split(separator: "=", maxSplits: 1)
                guard parts.count == 2 else { continue }
                var val = String(parts[1]).trimmingCharacters(in: .whitespaces)
                if let hashIdx = val.firstIndex(of: "#") {
                    val = String(val[..<hashIdx]).trimmingCharacters(in: .whitespaces)
                }
                val = val.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                if !val.isEmpty { return val }
            }
        }
        return nil
    }

    // MARK: - ChatGPT / Codex Wham Usage Endpoint

    private func usageEndpointURL(baseOverride: String?) -> URL {
        guard let baseOverride, !baseOverride.isEmpty else {
            return URL(string: "https://chatgpt.com/backend-api/wham/usage")!
        }
        let trimmed = baseOverride.hasSuffix("/") ? String(baseOverride.dropLast()) : baseOverride
        if trimmed.contains("/backend-api") {
            return URL(string: "\(trimmed)/wham/usage") ?? URL(string: "https://chatgpt.com/backend-api/wham/usage")!
        }
        return URL(string: "\(trimmed)/api/codex/usage") ?? URL(string: "https://chatgpt.com/backend-api/wham/usage")!
    }

    private func fetchWhamUsage(
        account: AccountConfig,
        accessToken: String,
        accountHeaderId: String?,
        baseURLOverride: String?,
        emailHint: String?,
        source: String
    ) async throws -> UsageSnapshot {
        var req = URLRequest(url: usageEndpointURL(baseOverride: baseURLOverride))
        req.httpMethod = "GET"
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("codex-cli", forHTTPHeaderField: "User-Agent")
        if let accountHeaderId, !accountHeaderId.isEmpty {
            req.setValue(accountHeaderId, forHTTPHeaderField: "ChatGPT-Account-Id")
        }

        let res = try await http.send(req)
        if res.statusCode == 401 || res.statusCode == 403 {
            throw ProviderError.unauthorized("Codex OAuth session expired (HTTP \(res.statusCode)). Run `codex login` to renew.")
        }
        if res.statusCode == 429 {
            throw ProviderError.rateLimited("Codex usage endpoint rate-limited (HTTP 429).")
        }
        guard (200..<300).contains(res.statusCode) else {
            throw ProviderError.httpStatus(res.statusCode, "Codex usage request failed.")
        }

        return try Self.parseWhamUsageResponse(
            data: res.body,
            accountId: account.id,
            emailHint: emailHint,
            source: source
        )
    }

    private func fetchWhamWithCookie(account: AccountConfig, cookieHeader: String) async throws -> UsageSnapshot {
        // Exchange ChatGPT browser session cookie for a short-lived Bearer accessToken via /api/auth/session
        var sessionReq = URLRequest(url: URL(string: "https://chatgpt.com/api/auth/session")!)
        sessionReq.httpMethod = "GET"
        sessionReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        sessionReq.setValue("application/json", forHTTPHeaderField: "Accept")

        if let sessionRes = try? await http.send(sessionReq),
           (200..<300).contains(sessionRes.statusCode),
           let sessionJSON = try? JSONSerialization.jsonObject(with: sessionRes.body) as? [String: Any],
           let accessToken = sessionJSON["accessToken"] as? String, !accessToken.isEmpty {
            let userObj = sessionJSON["user"] as? [String: Any]
            let email = userObj?["email"] as? String
            return try await fetchWhamUsage(
                account: account,
                accessToken: accessToken,
                accountHeaderId: account.auth.scopeIdentifier,
                baseURLOverride: account.auth.customBaseURL,
                emailHint: email,
                source: "ChatGPT Web Session"
            )
        }

        // Fallback: direct cookie request
        var req = URLRequest(url: usageEndpointURL(baseOverride: account.auth.customBaseURL))
        req.httpMethod = "GET"
        req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let ws = account.auth.scopeIdentifier, !ws.isEmpty {
            req.setValue(ws, forHTTPHeaderField: "ChatGPT-Account-Id")
        }

        let res = try await http.send(req)
        if res.statusCode == 401 || res.statusCode == 403 {
            throw ProviderError.unauthorized("ChatGPT session cookie expired (HTTP \(res.statusCode)).")
        }
        guard (200..<300).contains(res.statusCode) else {
            throw ProviderError.httpStatus(res.statusCode, "ChatGPT web usage request failed.")
        }
        return try Self.parseWhamUsageResponse(
            data: res.body,
            accountId: account.id,
            emailHint: nil,
            source: "ChatGPT Web Session"
        )
    }

    public static func detectPlan(rawPlanType: String?) -> (PlanTier?, String?) {
        guard let raw = rawPlanType?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return (nil, nil)
        }
        let lower = raw.lowercased()
        switch lower {
        case "free": return (.codexFree, "Free")
        case "plus": return (.codexPlus, "Plus")
        case "pro": return (.codexPro, "Pro")
        case "team", "business": return (.codexTeam, "Team")
        case "enterprise", "edu": return (.codexEnterprise, "Enterprise")
        default: return (nil, raw.capitalized)
        }
    }

    public static func parseWhamUsageResponse(
        data: Data,
        accountId: UUID,
        emailHint: String?,
        source: String,
        now: Date = Date()
    ) throws -> UsageSnapshot {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderError.parseError("Invalid Codex usage JSON.")
        }

        let (plan, planRaw) = detectPlan(rawPlanType: json["plan_type"] as? String)
        let email = (json["email"] as? String) ?? emailHint

        var windows: [UsageWindow] = []
        if let rateLimit = json["rate_limit"] as? [String: Any] {
            if let primary = rateLimit["primary_window"] as? [String: Any],
               let used = ParsingHelpers.doubleValue(primary["used_percent"]) {
                let dur = ParsingHelpers.doubleValue(primary["limit_window_seconds"]) ?? 18000
                let label = dur >= 2_000_000 ? "30d Monthly" : (dur >= 500_000 ? "7d Weekly" : "5h Window")
                let kind: WindowKind = dur >= 2_000_000 ? .monthly30d : (dur >= 500_000 ? .weekly7d : .session5h)
                windows.append(UsageWindow(
                    id: "primary",
                    kind: kind,
                    label: label,
                    usedPercent: used,
                    resetsAt: ParsingHelpers.parseISO8601(primary["reset_at"]),
                    windowDurationSeconds: dur
                ))
            }
            if let secondary = rateLimit["secondary_window"] as? [String: Any],
               let used = ParsingHelpers.doubleValue(secondary["used_percent"]) {
                let dur = ParsingHelpers.doubleValue(secondary["limit_window_seconds"]) ?? 604800
                let label = dur >= 2_000_000 ? "30d Monthly" : "7d Weekly"
                let kind: WindowKind = dur >= 2_000_000 ? .monthly30d : .weekly7d
                windows.append(UsageWindow(
                    id: "secondary",
                    kind: kind,
                    label: label,
                    usedPercent: used,
                    resetsAt: ParsingHelpers.parseISO8601(secondary["reset_at"]),
                    windowDurationSeconds: dur
                ))
            }
        }

        // Additional model-specific rate limits (e.g. Codex Spark)
        if let additional = json["additional_rate_limits"] as? [[String: Any]] {
            for item in additional {
                let limitName = (item["limit_name"] as? String) ?? "Extra Model"
                guard let rl = item["rate_limit"] as? [String: Any],
                      let primary = rl["primary_window"] as? [String: Any],
                      let used = ParsingHelpers.doubleValue(primary["used_percent"]) else { continue }
                let dur = ParsingHelpers.doubleValue(primary["limit_window_seconds"]) ?? 18000
                windows.append(UsageWindow(
                    id: "extra_\(limitName.lowercased().replacingOccurrences(of: " ", with: "_"))",
                    kind: .modelScoped,
                    label: limitName,
                    usedPercent: used,
                    resetsAt: ParsingHelpers.parseISO8601(primary["reset_at"]),
                    windowDurationSeconds: dur
                ))
            }
        }

        var spend: SpendSummary?
        if let credits = json["credits"] as? [String: Any],
           let balance = ParsingHelpers.doubleValue(credits["balance"]) {
            let unlimited = credits["unlimited"] as? Bool ?? false
            if !unlimited {
                spend = SpendSummary(
                    currencyCode: "USD",
                    spentAmount: 0,
                    limitAmount: nil,
                    remainingBalance: balance,
                    periodLabel: "Credits"
                )
            }
        }

        return UsageSnapshot(
            accountId: accountId,
            provider: .codex,
            detectedPlan: plan,
            detectedPlanRaw: planRaw,
            accountEmail: email,
            sourceDescription: source,
            windows: windows,
            spend: spend,
            fetchedAt: now,
            health: .ok
        )
    }

    // MARK: - OpenAI Organization Admin API

    private func fetchOpenAIAPI(account: AccountConfig, apiKey: String) async throws -> UsageSnapshot {
        let now = Date()
        let startOfMonth = Calendar(identifier: .gregorian).date(from: Calendar(identifier: .gregorian).dateComponents([.year, .month], from: now)) ?? now.addingTimeInterval(-30 * 86400)
        var components = URLComponents(string: "https://api.openai.com/v1/organization/costs")!
        var items = [
            URLQueryItem(name: "start_time", value: "\(Int(startOfMonth.timeIntervalSince1970))"),
            URLQueryItem(name: "end_time", value: "\(Int(now.timeIntervalSince1970))"),
            URLQueryItem(name: "bucket_width", value: "1d"),
            URLQueryItem(name: "limit", value: "31")
        ]
        if let projectId = account.auth.scopeIdentifier, !projectId.isEmpty {
            items.append(URLQueryItem(name: "project_ids", value: projectId))
        }
        components.queryItems = items

        var req = URLRequest(url: components.url!)
        req.httpMethod = "GET"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let res = try await http.send(req)
        if res.statusCode == 401 || res.statusCode == 403 {
            throw ProviderError.unauthorized("OpenAI Admin API key rejected (HTTP \(res.statusCode)). Organization Admin key (sk-admin-...) is required for cost reports.")
        }
        guard (200..<300).contains(res.statusCode),
              let json = try? JSONSerialization.jsonObject(with: res.body) as? [String: Any] else {
            throw ProviderError.httpStatus(res.statusCode, "OpenAI Organization costs request failed.")
        }

        var totalUSD = 0.0
        if let dataArr = json["data"] as? [[String: Any]] {
            for bucket in dataArr {
                if let results = bucket["results"] as? [[String: Any]] {
                    for row in results {
                        if let amountObj = row["amount"] as? [String: Any],
                           let val = ParsingHelpers.doubleValue(amountObj["value"]) {
                            totalUSD += val
                        }
                    }
                }
            }
        }

        let budget = account.auth.monthlyBudgetUSD ?? 100.0
        let pct = budget > 0 ? min(100, (totalUSD / budget) * 100) : 0

        return UsageSnapshot(
            accountId: account.id,
            provider: .codex,
            detectedPlan: .codexAPI,
            organizationName: account.auth.scopeIdentifier.map { "Project: \($0)" },
            sourceDescription: "OpenAI Admin API",
            windows: [
                UsageWindow(
                    id: "openai_mtd",
                    kind: .apiSpend,
                    label: "MTD Spend",
                    usedPercent: pct,
                    detailText: String(format: "$%.2f / $%.0f", totalUSD, budget)
                )
            ],
            spend: SpendSummary(currencyCode: "USD", spentAmount: totalUSD, limitAmount: account.auth.monthlyBudgetUSD, periodLabel: "MTD"),
            fetchedAt: now,
            health: .ok
        )
    }
}
