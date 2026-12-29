import Foundation

public enum ProviderError: Error, LocalizedError, Sendable, Equatable {
    case missingCredentials(String)
    case unauthorized(String)
    case rateLimited(String)
    case httpStatus(Int, String)
    case parseError(String)
    case networkError(String)

    public var errorDescription: String? {
        switch self {
        case .missingCredentials(let msg): return msg
        case .unauthorized(let msg): return msg
        case .rateLimited(let msg): return msg
        case .httpStatus(let code, let msg): return "HTTP \(code): \(msg)"
        case .parseError(let msg): return msg
        case .networkError(let msg): return msg
        }
    }

    public var isAuthFailure: Bool {
        switch self {
        case .missingCredentials, .unauthorized: true
        default: false
        }
    }
}

public protocol ProviderClient: Sendable {
    var provider: AIProvider { get }
    func fetchUsage(for account: AccountConfig, secret: String?) async throws -> UsageSnapshot
}

public final class ProviderRouter: Sendable {
    private let claude: ClaudeProvider
    private let codex: CodexProvider
    private let gemini: GeminiProvider

    public init(http: any HTTPTransport = URLSessionHTTPClient.shared, keychain: KeychainStore = .shared) {
        self.claude = ClaudeProvider(http: http, keychain: keychain)
        self.codex = CodexProvider(http: http)
        self.gemini = GeminiProvider(http: http)
    }

    public func fetchUsage(for account: AccountConfig, secret: String?) async throws -> UsageSnapshot {
        if account.auth.kind == .demo {
            return DemoSnapshotFactory.snapshot(for: account)
        }
        switch account.provider {
        case .claude:
            return try await claude.fetchUsage(for: account, secret: secret)
        case .codex:
            return try await codex.fetchUsage(for: account, secret: secret)
        case .gemini:
            return try await gemini.fetchUsage(for: account, secret: secret)
        }
    }
}

public enum DemoSnapshotFactory {
    public static func sampleAccounts() -> [AccountConfig] {
        [
            AccountConfig(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111101")!,
                provider: .claude,
                customName: "회사 Claude Max",
                shortLabel: "회사C",
                accentColor: .terracotta,
                planOverride: .claudeMax20x,
                auth: AccountAuthConfig(kind: .demo),
                pinnedToMenuBar: true,
                sortOrder: 0
            ),
            AccountConfig(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111102")!,
                provider: .codex,
                customName: "개인 Codex Pro",
                shortLabel: "개인O",
                accentColor: .emerald,
                planOverride: .codexPro,
                auth: AccountAuthConfig(kind: .demo),
                pinnedToMenuBar: true,
                sortOrder: 1
            ),
            AccountConfig(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111103")!,
                provider: .gemini,
                customName: "사이드 Gemini Ultra",
                shortLabel: "젬U",
                accentColor: .indigo,
                planOverride: .geminiAIUltra,
                auth: AccountAuthConfig(kind: .demo),
                pinnedToMenuBar: true,
                sortOrder: 2
            ),
            AccountConfig(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111104")!,
                provider: .claude,
                customName: "Anthropic API",
                shortLabel: "C-API",
                accentColor: .amber,
                planOverride: .claudeAPI,
                auth: AccountAuthConfig(kind: .demo, monthlyBudgetUSD: 200),
                pinnedToMenuBar: false,
                sortOrder: 3
            )
        ]
    }

    public static func snapshot(for account: AccountConfig, now: Date = Date()) -> UsageSnapshot {
        switch account.provider {
        case .claude:
            if account.planOverride == .claudeAPI {
                return UsageSnapshot(
                    accountId: account.id,
                    provider: .claude,
                    detectedPlan: .claudeAPI,
                    accountEmail: "billing@company.dev",
                    organizationName: "Engineering Org",
                    sourceDescription: "Demo Admin API",
                    windows: [
                        UsageWindow(
                            id: "api_budget",
                            kind: .apiSpend,
                            label: "Monthly Budget",
                            usedPercent: 46,
                            resetsAt: now.addingTimeInterval(11 * 86400),
                            windowDurationSeconds: 30 * 86400,
                            detailText: "$92.40 / $200.00"
                        )
                    ],
                    spend: SpendSummary(currencyCode: "USD", spentAmount: 92.40, limitAmount: 200.0, periodLabel: "30d"),
                    fetchedAt: now,
                    health: .ok
                )
            }
            return UsageSnapshot(
                accountId: account.id,
                provider: .claude,
                detectedPlan: account.planOverride ?? .claudeMax20x,
                accountEmail: "dev@company.com",
                organizationName: "Acme Corp",
                sourceDescription: "Demo OAuth",
                windows: [
                    UsageWindow(
                        id: "five_hour",
                        kind: .session5h,
                        label: "5h Session",
                        usedPercent: 64,
                        resetsAt: now.addingTimeInterval(2 * 3600 + 18 * 60),
                        windowDurationSeconds: 5 * 3600
                    ),
                    UsageWindow(
                        id: "seven_day",
                        kind: .weekly7d,
                        label: "7d Weekly",
                        usedPercent: 38,
                        resetsAt: now.addingTimeInterval(3 * 86400 + 6 * 3600),
                        windowDurationSeconds: 7 * 86400
                    ),
                    UsageWindow(
                        id: "sonnet_weekly",
                        kind: .modelScoped,
                        label: "Sonnet 7d",
                        usedPercent: 22,
                        resetsAt: now.addingTimeInterval(3 * 86400 + 6 * 3600),
                        windowDurationSeconds: 7 * 86400
                    )
                ],
                spend: SpendSummary(currencyCode: "USD", spentAmount: 12.80, limitAmount: 50.0, periodLabel: "Extra Usage"),
                fetchedAt: now,
                health: .ok
            )

        case .codex:
            return UsageSnapshot(
                accountId: account.id,
                provider: .codex,
                detectedPlan: account.planOverride ?? .codexPro,
                accountEmail: "personal@me.com",
                sourceDescription: "Demo OAuth",
                windows: [
                    UsageWindow(
                        id: "primary",
                        kind: .session5h,
                        label: "5h Window",
                        usedPercent: 81,
                        resetsAt: now.addingTimeInterval(1 * 3600 + 42 * 60),
                        windowDurationSeconds: 5 * 3600
                    ),
                    UsageWindow(
                        id: "secondary",
                        kind: .weekly7d,
                        label: "7d Weekly",
                        usedPercent: 52,
                        resetsAt: now.addingTimeInterval(4 * 86400 + 9 * 3600),
                        windowDurationSeconds: 7 * 86400
                    ),
                    UsageWindow(
                        id: "codex_spark",
                        kind: .modelScoped,
                        label: "Codex Spark",
                        usedPercent: 15,
                        resetsAt: now.addingTimeInterval(1 * 3600 + 42 * 60),
                        windowDurationSeconds: 5 * 3600
                    )
                ],
                fetchedAt: now,
                health: .ok
            )

        case .gemini:
            return UsageSnapshot(
                accountId: account.id,
                provider: .gemini,
                detectedPlan: account.planOverride ?? .geminiAIUltra,
                accountEmail: "sideproject@gmail.com",
                sourceDescription: "Demo Code Assist",
                windows: [
                    UsageWindow(
                        id: "gemini_pro",
                        kind: .session5h,
                        label: "Gemini Pro",
                        usedPercent: 29,
                        resetsAt: now.addingTimeInterval(3 * 3600 + 50 * 60),
                        windowDurationSeconds: 24 * 3600
                    ),
                    UsageWindow(
                        id: "gemini_flash",
                        kind: .modelScoped,
                        label: "Gemini Flash",
                        usedPercent: 11,
                        resetsAt: now.addingTimeInterval(3 * 3600 + 50 * 60),
                        windowDurationSeconds: 24 * 3600
                    )
                ],
                fetchedAt: now,
                health: .ok
            )
        }
    }

    public static func sampleHistory(base: Double, now: Date = Date()) -> [UsageHistoryPoint] {
        (0..<12).map { idx in
            let offset = Double(11 - idx) * -1800
            let drift = Double(idx) * 2.8
            let wave = sin(Double(idx) * 0.9) * 5.0
            let val = max(4, min(98, base - 26 + drift + wave))
            return UsageHistoryPoint(
                timestamp: now.addingTimeInterval(offset),
                primaryUsedPercent: val,
                secondaryUsedPercent: max(2, val * 0.6)
            )
        }
    }
}
