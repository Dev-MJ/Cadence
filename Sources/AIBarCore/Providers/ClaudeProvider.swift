import Foundation

public final class ClaudeProvider: ProviderClient, Sendable {
    public let provider: AIProvider = .claude
    private let http: any HTTPTransport
    private let keychain: KeychainStore

    private static let usageURL = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private static let profileURL = URL(string: "https://api.anthropic.com/api/oauth/profile")!
    private static let adminCostURL = URL(string: "https://api.anthropic.com/v1/organizations/cost_report")!
    private static let claudeWebOrgsURL = URL(string: "https://claude.ai/api/organizations")!
    private static let platformOrgsURL = URL(string: "https://platform.claude.com/api/organizations")!

    public init(http: any HTTPTransport = URLSessionHTTPClient.shared, keychain: KeychainStore = .shared) {
        self.http = http
        self.keychain = keychain
    }

    public func fetchUsage(for account: AccountConfig, secret: String?) async throws -> UsageSnapshot {
        switch account.auth.kind {
        case .demo:
            return DemoSnapshotFactory.snapshot(for: account)
        case .adminOrAPIKey:
            let key = (secret ?? ProcessInfo.processInfo.environment["ANTHROPIC_ADMIN_KEY"] ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                throw ProviderError.missingCredentials("Anthropic Admin API key (sk-ant-admin...) is required.")
            }
            return try await fetchAdminAPI(account: account, adminKey: key)
        case .sessionCookie:
            let cookie = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cookie.isEmpty else {
                throw ProviderError.missingCredentials("Claude Web/Console Cookie header (sessionKey=...) is required.")
            }
            if account.planOverride == .claudeAPI {
                return try await fetchPlatformCookie(account: account, cookieHeader: cookie)
            }
            // Prefer claude.ai subscription usage first; fall back to platform.claude.com API credits
            do {
                return try await fetchClaudeWebSubscription(account: account, cookieHeader: cookie)
            } catch let err as ProviderError where err.isAuthFailure {
                // Retry against platform.claude.com in case the user logged into Console rather than claude.ai
                return try await fetchPlatformCookie(account: account, cookieHeader: cookie)
            } catch {
                if let platformSnap = try? await fetchPlatformCookie(account: account, cookieHeader: cookie) {
                    return platformSnap
                }
                throw error
            }
        case .oauthToken:
            let token = (secret ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else {
                throw ProviderError.missingCredentials("Claude OAuth access token is required.")
            }
            return try await fetchOAuthUsage(account: account, accessToken: token, source: "OAuth Token")
        case .customProfilePath:
            let dir = account.auth.profilePath ?? "~/.claude"
            guard let token = Self.readCredentialsFile(directory: dir) else {
                throw ProviderError.missingCredentials("No Claude OAuth credentials found in \(dir).")
            }
            return try await fetchOAuthUsage(account: account, accessToken: token, source: "Profile OAuth")
        case .localAuto:
            if let token = resolveLocalOAuthToken() {
                return try await fetchOAuthUsage(account: account, accessToken: token, source: "Claude Code OAuth")
            }
            if let adminKey = ProcessInfo.processInfo.environment["ANTHROPIC_ADMIN_KEY"], !adminKey.isEmpty {
                return try await fetchAdminAPI(account: account, adminKey: adminKey)
            }
            throw ProviderError.missingCredentials("No local Claude Code credentials found. Run `claude` login or add an OAuth token / Cookie / Admin API key.")
        }
    }

    // MARK: - Local Credential Discovery

    public func resolveLocalOAuthToken() -> String? {
        if let fileToken = Self.readCredentialsFile(directory: "~/.claude") {
            return fileToken
        }
        if let raw = keychain.readExternalGenericPassword(service: "Claude Code-credentials"),
           let token = Self.extractAccessToken(fromJSONString: raw) {
            return token
        }
        return nil
    }

    public static func readCredentialsFile(directory: String) -> String? {
        let base = URL(fileURLWithPath: ParsingHelpers.expandTilde(directory), isDirectory: true)
        let candidates = [
            base.appendingPathComponent(".credentials.json"),
            base.appendingPathComponent("credentials.json")
        ]
        for url in candidates {
            if let text = try? String(contentsOf: url, encoding: .utf8),
               let token = extractAccessToken(fromJSONString: text) {
                return token
            }
        }
        return nil
    }

    public static func extractAccessToken(fromJSONString raw: String) -> String? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let oauth = json["claudeAiOauth"] as? [String: Any],
           let token = oauth["accessToken"] as? String, !token.isEmpty {
            return token
        }
        if let token = json["access_token"] as? String, !token.isEmpty {
            return token
        }
        if let token = json["accessToken"] as? String, !token.isEmpty {
            return token
        }
        return nil
    }

    // MARK: - OAuth Usage + Profile

    private func fetchOAuthUsage(account: AccountConfig, accessToken: String, source: String) async throws -> UsageSnapshot {
        var request = URLRequest(url: Self.usageURL)
        request.httpMethod = "GET"
        Self.applyOAuthHeaders(to: &request, accessToken: accessToken)

        let response = try await http.send(request)
        if response.statusCode == 401 || response.statusCode == 403 {
            throw ProviderError.unauthorized("Claude OAuth token expired or unauthorized (HTTP \(response.statusCode)).")
        }
        if response.statusCode == 429 {
            throw ProviderError.rateLimited("Claude usage API rate-limited (HTTP 429).")
        }
        guard (200..<300).contains(response.statusCode) else {
            throw ProviderError.httpStatus(response.statusCode, "Claude OAuth usage fetch failed.")
        }

        // Best-effort profile lookup for plan tier & email
        let profile = await fetchProfileBestEffort(accessToken: accessToken)

        return try Self.parseOAuthUsageResponse(
            data: response.body,
            profile: profile,
            accountId: account.id,
            source: source
        )
    }

    private func fetchProfileBestEffort(accessToken: String) async -> ClaudeProfileData? {
        var request = URLRequest(url: Self.profileURL)
        request.httpMethod = "GET"
        Self.applyOAuthHeaders(to: &request, accessToken: accessToken)
        guard let response = try? await http.send(request),
              (200..<300).contains(response.statusCode),
              let json = try? JSONSerialization.jsonObject(with: response.body) as? [String: Any] else {
            return nil
        }
        let email = (json["account"] as? [String: Any])?["email"] as? String
        let org = json["organization"] as? [String: Any]
        let orgName = org?["name"] as? String
        let orgType = org?["organization_type"] as? String
        let rateTier = org?["rate_limit_tier"] as? String
        return ClaudeProfileData(email: email, organizationName: orgName, organizationType: orgType, rateLimitTier: rateTier)
    }

    private static func applyOAuthHeaders(to request: inout URLRequest, accessToken: String) {
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("claude-cli/2.1.294 (external, cli)", forHTTPHeaderField: "User-Agent")
    }

    public struct ClaudeProfileData: Sendable {
        public var email: String?
        public var organizationName: String?
        public var organizationType: String?
        public var rateLimitTier: String?

        public init(email: String? = nil, organizationName: String? = nil, organizationType: String? = nil, rateLimitTier: String? = nil) {
            self.email = email
            self.organizationName = organizationName
            self.organizationType = organizationType
            self.rateLimitTier = rateLimitTier
        }
    }

    public static func detectPlan(profile: ClaudeProfileData?) -> (PlanTier?, String?) {
        guard let profile else { return (nil, nil) }
        let orgType = (profile.organizationType ?? "").lowercased()
        let tier = (profile.rateLimitTier ?? "").lowercased()

        if orgType.contains("enterprise") {
            return (.claudeEnterprise, "Enterprise")
        }
        if orgType.contains("team") {
            return (.claudeTeam, "Team")
        }
        if orgType.contains("max") || tier.contains("max") {
            if tier.contains("20x") || tier.contains("ultra") {
                return (.claudeMax20x, "Max 20x")
            }
            return (.claudeMax5x, "Max 5x")
        }
        if orgType.contains("pro") || tier.contains("pro") {
            return (.claudePro, "Pro")
        }
        if orgType.contains("free") {
            return (.claudeFree, "Free")
        }
        if !orgType.isEmpty {
            let cleaned = orgType.replacingOccurrences(of: "claude_", with: "").capitalized
            return (nil, cleaned)
        }
        return (nil, nil)
    }

    public static func parseOAuthUsageResponse(
        data: Data,
        profile: ClaudeProfileData?,
        accountId: UUID,
        source: String,
        now: Date = Date()
    ) throws -> UsageSnapshot {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderError.parseError("Invalid Claude OAuth usage JSON.")
        }

        var windows: [UsageWindow] = []

        if let fiveHour = json["five_hour"] as? [String: Any],
           let util = ParsingHelpers.doubleValue(fiveHour["utilization"]) {
            windows.append(UsageWindow(
                id: "five_hour",
                kind: .session5h,
                label: "5h Session",
                usedPercent: util,
                resetsAt: ParsingHelpers.parseISO8601(fiveHour["resets_at"]),
                windowDurationSeconds: 5 * 3600
            ))
        }

        if let sevenDay = json["seven_day"] as? [String: Any],
           let util = ParsingHelpers.doubleValue(sevenDay["utilization"]) {
            windows.append(UsageWindow(
                id: "seven_day",
                kind: .weekly7d,
                label: "7d Weekly",
                usedPercent: util,
                resetsAt: ParsingHelpers.parseISO8601(sevenDay["resets_at"]),
                windowDurationSeconds: 7 * 86400
            ))
        }

        // Legacy model-scoped weekly keys
        for (key, label) in [("seven_day_sonnet", "Sonnet 7d"), ("seven_day_opus", "Opus 7d")] {
            if let modelObj = json[key] as? [String: Any],
               let util = ParsingHelpers.doubleValue(modelObj["utilization"]) {
                windows.append(UsageWindow(
                    id: key,
                    kind: .modelScoped,
                    label: label,
                    usedPercent: util,
                    resetsAt: ParsingHelpers.parseISO8601(modelObj["resets_at"]),
                    windowDurationSeconds: 7 * 86400
                ))
            }
        }

        // Modern `limits` array (`kind: "weekly_scoped"`)
        if let limits = json["limits"] as? [[String: Any]] {
            for entry in limits {
                guard entry["kind"] as? String == "weekly_scoped",
                      let scope = entry["scope"] as? [String: Any],
                      let model = scope["model"] as? [String: Any],
                      let name = model["display_name"] as? String,
                      let pct = ParsingHelpers.doubleValue(entry["percent"]) else { continue }
                let id = "scoped_\(name.lowercased())"
                if !windows.contains(where: { $0.id == id }) {
                    windows.append(UsageWindow(
                        id: id,
                        kind: .modelScoped,
                        label: "\(name) 7d",
                        usedPercent: pct,
                        resetsAt: ParsingHelpers.parseISO8601(entry["resets_at"]),
                        windowDurationSeconds: 7 * 86400
                    ))
                }
            }
        }

        var spend: SpendSummary?
        if let extra = json["extra_usage"] as? [String: Any], extra["is_enabled"] as? Bool == true {
            let currency = extra["currency"] as? String ?? "USD"
            let decimals = ParsingHelpers.doubleValue(extra["decimal_places"]) ?? 2
            let scale = pow(10.0, decimals)
            let used = (ParsingHelpers.doubleValue(extra["used_credits"]) ?? 0) / scale
            let limit = ParsingHelpers.doubleValue(extra["monthly_limit"]).map { $0 / scale }
            spend = SpendSummary(
                currencyCode: currency,
                spentAmount: used,
                limitAmount: (limit ?? 0) > 0 ? limit : nil,
                periodLabel: "Extra Usage"
            )
        }

        let (plan, planRaw) = detectPlan(profile: profile)

        return UsageSnapshot(
            accountId: accountId,
            provider: .claude,
            detectedPlan: plan,
            detectedPlanRaw: planRaw,
            accountEmail: profile?.email,
            organizationName: profile?.organizationName,
            sourceDescription: source,
            windows: windows,
            spend: spend,
            fetchedAt: now,
            health: .ok
        )
    }

    public struct ClaudeOrganizationSummary: Sendable, Identifiable, Equatable, Hashable {
        public var id: String { uuid }
        public var uuid: String
        public var name: String
        public var capabilities: [String]
        public var rateLimitTier: String?
        public var billingType: String?
        public var isAPIOrg: Bool { capabilities.contains("api") && !capabilities.contains("chat") }

        public init(uuid: String, name: String, capabilities: [String], rateLimitTier: String? = nil, billingType: String? = nil) {
            self.uuid = uuid
            self.name = name
            self.capabilities = capabilities
            self.rateLimitTier = rateLimitTier
            self.billingType = billingType
        }

        public var displayLabel: String {
            let kind = isAPIOrg ? "API Console" : (billingType ?? rateLimitTier ?? "Subscription")
            return "\(name) (\(kind))"
        }
    }

    public func fetchWebOrganizations(cookieHeader: String, consoleOnly: Bool = false) async throws -> [ClaudeOrganizationSummary] {
        let urls: [URL] = consoleOnly
            ? [Self.platformOrgsURL]
            : [Self.claudeWebOrgsURL, Self.platformOrgsURL]

        var collected: [ClaudeOrganizationSummary] = []
        var seenUUIDs: Set<String> = []

        for url in urls {
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            guard let res = try? await http.send(req),
                  (200..<300).contains(res.statusCode),
                  let orgs = try? JSONSerialization.jsonObject(with: res.body) as? [[String: Any]] else {
                continue
            }
            for org in orgs {
                guard let uuid = org["uuid"] as? String, !uuid.isEmpty, !seenUUIDs.contains(uuid) else { continue }
                seenUUIDs.insert(uuid)
                let name = (org["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                collected.append(ClaudeOrganizationSummary(
                    uuid: uuid,
                    name: (name?.isEmpty == false ? name! : uuid),
                    capabilities: org["capabilities"] as? [String] ?? [],
                    rateLimitTier: org["rate_limit_tier"] as? String,
                    billingType: org["billing_type"] as? String
                ))
            }
        }
        return collected
    }

    public static func selectOrganization(
        from orgs: [[String: Any]],
        preferredScope: String?,
        requireAPICapability: Bool
    ) -> [String: Any]? {
        let scope = preferredScope?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let scope, !scope.isEmpty {
            if let exact = orgs.first(where: { ($0["uuid"] as? String)?.caseInsensitiveCompare(scope) == .orderedSame }) {
                return exact
            }
            if let byName = orgs.first(where: { ($0["name"] as? String)?.localizedCaseInsensitiveContains(scope) == true }) {
                return byName
            }
        }
        if requireAPICapability {
            return orgs.first(where: { ($0["capabilities"] as? [String] ?? []).contains("api") })
        }
        let chatOrgs = orgs.filter { org in
            let caps = org["capabilities"] as? [String] ?? []
            return caps.contains("chat") || !caps.contains("api")
        }
        return chatOrgs.first ?? orgs.first
    }

    // MARK: - Claude.ai Web Subscription (Session Cookie)

    private func fetchClaudeWebSubscription(account: AccountConfig, cookieHeader: String) async throws -> UsageSnapshot {
        var orgReq = URLRequest(url: Self.claudeWebOrgsURL)
        orgReq.httpMethod = "GET"
        orgReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        orgReq.setValue("application/json", forHTTPHeaderField: "Accept")
        orgReq.setValue("https://claude.ai", forHTTPHeaderField: "Origin")
        orgReq.setValue("https://claude.ai/settings/usage", forHTTPHeaderField: "Referer")

        let orgRes = try await http.send(orgReq)
        if orgRes.statusCode == 401 || orgRes.statusCode == 403 {
            throw ProviderError.unauthorized("Claude.ai web session expired (HTTP \(orgRes.statusCode)).")
        }
        guard (200..<300).contains(orgRes.statusCode),
              let orgs = try? JSONSerialization.jsonObject(with: orgRes.body) as? [[String: Any]] else {
            throw ProviderError.parseError("Could not read claude.ai organizations.")
        }

        guard let selectedOrg = Self.selectOrganization(
            from: orgs,
            preferredScope: account.auth.scopeIdentifier,
            requireAPICapability: false
        ),
              let uuid = selectedOrg["uuid"] as? String else {
            throw ProviderError.parseError("No Claude.ai organization found.")
        }

        let orgName = selectedOrg["name"] as? String
        let rateTier = selectedOrg["rate_limit_tier"] as? String
        let billingType = selectedOrg["billing_type"] as? String

        let usageURL = URL(string: "https://claude.ai/api/organizations/\(uuid)/usage")!
        var usageReq = URLRequest(url: usageURL)
        usageReq.httpMethod = "GET"
        usageReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        usageReq.setValue("application/json", forHTTPHeaderField: "Accept")
        usageReq.setValue("https://claude.ai/settings/usage", forHTTPHeaderField: "Referer")

        let usageRes = try await http.send(usageReq)
        if usageRes.statusCode == 401 || usageRes.statusCode == 403 {
            throw ProviderError.unauthorized("Claude.ai usage request unauthorized (HTTP \(usageRes.statusCode)).")
        }
        guard (200..<300).contains(usageRes.statusCode) else {
            throw ProviderError.httpStatus(usageRes.statusCode, "Claude.ai web usage request failed.")
        }

        let profile = ClaudeProfileData(
            email: nil,
            organizationName: orgName,
            organizationType: billingType ?? orgName,
            rateLimitTier: rateTier
        )
        return try Self.parseOAuthUsageResponse(
            data: usageRes.body,
            profile: profile,
            accountId: account.id,
            source: "Claude Web Session"
        )
    }

    // MARK: - Claude Platform Console (Session Cookie)

    private func fetchPlatformCookie(account: AccountConfig, cookieHeader: String) async throws -> UsageSnapshot {
        var orgReq = URLRequest(url: Self.platformOrgsURL)
        orgReq.httpMethod = "GET"
        orgReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        orgReq.setValue("application/json", forHTTPHeaderField: "Accept")

        let orgRes = try await http.send(orgReq)
        if orgRes.statusCode == 401 || orgRes.statusCode == 403 {
            throw ProviderError.unauthorized("Claude Console session expired (HTTP \(orgRes.statusCode)).")
        }
        guard (200..<300).contains(orgRes.statusCode),
              let orgs = try? JSONSerialization.jsonObject(with: orgRes.body) as? [[String: Any]] else {
            throw ProviderError.parseError("Could not read Claude Console organizations.")
        }

        guard let selectedOrg = Self.selectOrganization(
            from: orgs,
            preferredScope: account.auth.scopeIdentifier,
            requireAPICapability: true
        ),
              let uuid = selectedOrg["uuid"] as? String else {
            throw ProviderError.parseError("No Claude Console API organization found for this session.")
        }

        let orgName = selectedOrg["name"] as? String
        let creditsURL = URL(string: "https://platform.claude.com/api/organizations/\(uuid)/prepaid/credits")!
        var creditsReq = URLRequest(url: creditsURL)
        creditsReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        creditsReq.setValue("application/json", forHTTPHeaderField: "Accept")

        let creditsRes = try await http.send(creditsReq)
        guard (200..<300).contains(creditsRes.statusCode),
              let creditsJSON = try? JSONSerialization.jsonObject(with: creditsRes.body) as? [String: Any] else {
            throw ProviderError.httpStatus(creditsRes.statusCode, "Could not fetch Claude Console prepaid credits.")
        }

        let amountMinor = ParsingHelpers.doubleValue(creditsJSON["amount"]) ?? 0
        let balanceObj = creditsJSON["balance"] as? [String: Any]
        let creditObj = balanceObj?["credits"] as? [String: Any]
        let exponent = ParsingHelpers.doubleValue(creditObj?["exponent"]) ?? 2
        let remaining = amountMinor / pow(10.0, exponent)

        // Optional month-to-date spend
        var mtdSpend: Double = 0
        if let spendURL = URL(string: "https://platform.claude.com/api/organizations/\(uuid)/current_spend") {
            var spendReq = URLRequest(url: spendURL)
            spendReq.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
            spendReq.setValue("application/json", forHTTPHeaderField: "Accept")
            if let spendRes = try? await http.send(spendReq),
               (200..<300).contains(spendRes.statusCode),
               let spendJSON = try? JSONSerialization.jsonObject(with: spendRes.body) as? [String: Any],
               let rawSpend = ParsingHelpers.doubleValue(spendJSON["amount"]) {
                mtdSpend = rawSpend / 100.0
            }
        }

        let budget = account.auth.monthlyBudgetUSD ?? (remaining + mtdSpend)
        let usedPct = budget > 0 ? min(100, (mtdSpend / budget) * 100) : 0

        let spendSummary = SpendSummary(
            currencyCode: "USD",
            spentAmount: mtdSpend,
            limitAmount: account.auth.monthlyBudgetUSD,
            remainingBalance: remaining,
            periodLabel: "Console MTD"
        )

        return UsageSnapshot(
            accountId: account.id,
            provider: .claude,
            detectedPlan: .claudeAPI,
            organizationName: orgName,
            sourceDescription: "Console Session",
            windows: [
                UsageWindow(
                    id: "console_credits",
                    kind: .creditBalance,
                    label: "API Credits",
                    usedPercent: usedPct,
                    detailText: String(format: "$%.2f left · $%.2f MTD", remaining, mtdSpend)
                )
            ],
            spend: spendSummary,
            fetchedAt: Date(),
            health: .ok
        )
    }

    // MARK: - Anthropic Admin API

    private func fetchAdminAPI(account: AccountConfig, adminKey: String) async throws -> UsageSnapshot {
        let now = Date()
        let startOfMonth = Calendar(identifier: .gregorian).date(from: Calendar(identifier: .gregorian).dateComponents([.year, .month], from: now)) ?? now.addingTimeInterval(-30 * 86400)
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime]

        var components = URLComponents(url: Self.adminCostURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "starting_at", value: fmt.string(from: startOfMonth)),
            URLQueryItem(name: "ending_at", value: fmt.string(from: now)),
            URLQueryItem(name: "bucket_width", value: "1d")
        ]

        var req = URLRequest(url: components.url!)
        req.httpMethod = "GET"
        req.setValue(adminKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let res = try await http.send(req)
        if res.statusCode == 401 || res.statusCode == 403 {
            throw ProviderError.unauthorized("Anthropic Admin API key rejected (HTTP \(res.statusCode)).")
        }
        guard (200..<300).contains(res.statusCode),
              let json = try? JSONSerialization.jsonObject(with: res.body) as? [String: Any] else {
            throw ProviderError.httpStatus(res.statusCode, "Anthropic Admin API request failed.")
        }

        var totalUSD = 0.0
        if let buckets = json["data"] as? [[String: Any]] {
            for bucket in buckets {
                if let results = bucket["results"] as? [[String: Any]] {
                    for row in results {
                        if let amount = ParsingHelpers.doubleValue(row["amount"]) {
                            // Anthropic cost_report returns cents as decimal string
                            totalUSD += amount / 100.0
                        }
                    }
                }
            }
        }

        let budget = account.auth.monthlyBudgetUSD ?? 100.0
        let pct = budget > 0 ? min(100, (totalUSD / budget) * 100) : 0

        return UsageSnapshot(
            accountId: account.id,
            provider: .claude,
            detectedPlan: .claudeAPI,
            sourceDescription: "Admin API",
            windows: [
                UsageWindow(
                    id: "admin_mtd",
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
