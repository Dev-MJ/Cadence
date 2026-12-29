import Foundation

public enum AIProvider: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case claude
    case codex
    case gemini

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .gemini: "Gemini"
        }
    }

    public var companyName: String {
        switch self {
        case .claude: "Anthropic"
        case .codex: "OpenAI"
        case .gemini: "Google"
        }
    }

    public var shortCode: String {
        switch self {
        case .claude: "C"
        case .codex: "O"
        case .gemini: "G"
        }
    }

    public var defaultAccent: AccountColor {
        switch self {
        case .claude: .terracotta
        case .codex: .emerald
        case .gemini: .indigo
        }
    }

    public var availablePlans: [PlanTier] {
        PlanTier.allCases.filter { $0.provider == self }
    }

    public var dashboardURL: URL {
        switch self {
        case .claude: URL(string: "https://claude.ai/settings/usage")!
        case .codex: URL(string: "https://chatgpt.com/#settings/Usage")!
        case .gemini: URL(string: "https://gemini.google.com/usage")!
        }
    }
}

public enum PlanTier: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    // Claude plans
    case claudeFree = "claude_free"
    case claudePro = "claude_pro"
    case claudeMax5x = "claude_max_5x"
    case claudeMax20x = "claude_max_20x"
    case claudeTeam = "claude_team"
    case claudeEnterprise = "claude_enterprise"
    case claudeAPI = "claude_api"

    // Codex / OpenAI plans
    case codexFree = "codex_free"
    case codexPlus = "codex_plus"
    case codexPro = "codex_pro"
    case codexTeam = "codex_team"
    case codexEnterprise = "codex_enterprise"
    case codexAPI = "codex_api"

    // Gemini / Google plans
    case geminiFree = "gemini_free"
    case geminiAIPro = "gemini_ai_pro"
    case geminiAIUltra = "gemini_ai_ultra"
    case geminiWorkspace = "gemini_workspace"
    case geminiCodeAssistStandard = "gemini_code_assist_standard"
    case geminiCodeAssistEnterprise = "gemini_code_assist_enterprise"
    case geminiAPI = "gemini_api"

    public var id: String { rawValue }

    public var provider: AIProvider {
        switch self {
        case .claudeFree, .claudePro, .claudeMax5x, .claudeMax20x, .claudeTeam, .claudeEnterprise, .claudeAPI:
            return .claude
        case .codexFree, .codexPlus, .codexPro, .codexTeam, .codexEnterprise, .codexAPI:
            return .codex
        case .geminiFree, .geminiAIPro, .geminiAIUltra, .geminiWorkspace,
             .geminiCodeAssistStandard, .geminiCodeAssistEnterprise, .geminiAPI:
            return .gemini
        }
    }

    public var displayName: String {
        switch self {
        case .claudeFree: "Free"
        case .claudePro: "Pro"
        case .claudeMax5x: "Max 5x"
        case .claudeMax20x: "Max 20x"
        case .claudeTeam: "Team"
        case .claudeEnterprise: "Enterprise"
        case .claudeAPI: "API / Console"
        case .codexFree: "Free"
        case .codexPlus: "Plus"
        case .codexPro: "Pro"
        case .codexTeam: "Team"
        case .codexEnterprise: "Enterprise"
        case .codexAPI: "API"
        case .geminiFree: "Free"
        case .geminiAIPro: "AI Pro"
        case .geminiAIUltra: "AI Ultra"
        case .geminiWorkspace: "Workspace"
        case .geminiCodeAssistStandard: "Code Assist Std"
        case .geminiCodeAssistEnterprise: "Code Assist Ent"
        case .geminiAPI: "Gemini API"
        }
    }

    public var isAPIBased: Bool {
        switch self {
        case .claudeAPI, .codexAPI, .geminiAPI: true
        default: false
        }
    }
}

public enum AccountColor: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case terracotta
    case emerald
    case indigo
    case sky
    case amber
    case rose
    case violet
    case slate

    public var id: String { rawValue }

    public var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .terracotta: (0.85, 0.47, 0.34)
        case .emerald: (0.16, 0.72, 0.51)
        case .indigo: (0.38, 0.45, 0.95)
        case .sky: (0.14, 0.65, 0.94)
        case .amber: (0.95, 0.65, 0.15)
        case .rose: (0.91, 0.32, 0.48)
        case .violet: (0.62, 0.42, 0.92)
        case .slate: (0.48, 0.54, 0.63)
        }
    }

    public var labelKey: L10nKey {
        switch self {
        case .terracotta: .colorTerracotta
        case .emerald: .colorEmerald
        case .indigo: .colorIndigo
        case .sky: .colorSky
        case .amber: .colorAmber
        case .rose: .colorRose
        case .violet: .colorViolet
        case .slate: .colorSlate
        }
    }
}

public enum AuthMethodKind: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case localAuto = "local_auto"
    case customProfilePath = "custom_profile_path"
    case oauthToken = "oauth_token"
    case sessionCookie = "session_cookie"
    case adminOrAPIKey = "admin_or_api_key"
    case demo = "demo"

    public var id: String { rawValue }
}

public struct AccountAuthConfig: Codable, Sendable, Equatable, Hashable {
    public var kind: AuthMethodKind
    /// Custom CLI home/profile directory (e.g. ~/.codex-work, ~/.gemini-personal, ~/.claude-work)
    public var profilePath: String?
    /// Optional workspace / organization / project / Google account slot identifier
    public var scopeIdentifier: String?
    /// Optional monthly budget (USD) for API key accounts when upstream has no hard cap
    public var monthlyBudgetUSD: Double?
    /// Optional custom endpoint override
    public var customBaseURL: String?

    public init(
        kind: AuthMethodKind = .localAuto,
        profilePath: String? = nil,
        scopeIdentifier: String? = nil,
        monthlyBudgetUSD: Double? = nil,
        customBaseURL: String? = nil
    ) {
        self.kind = kind
        self.profilePath = profilePath
        self.scopeIdentifier = scopeIdentifier
        self.monthlyBudgetUSD = monthlyBudgetUSD
        self.customBaseURL = customBaseURL
    }
}

public struct AccountConfig: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: UUID
    public var provider: AIProvider
    public var customName: String
    public var shortLabel: String
    public var accentColor: AccountColor
    public var planOverride: PlanTier?
    public var auth: AccountAuthConfig
    public var isEnabled: Bool
    public var pinnedToMenuBar: Bool
    public var menuBarTemplateOverride: MenuBarTemplate?
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        provider: AIProvider,
        customName: String,
        shortLabel: String = "",
        accentColor: AccountColor? = nil,
        planOverride: PlanTier? = nil,
        auth: AccountAuthConfig = AccountAuthConfig(),
        isEnabled: Bool = true,
        pinnedToMenuBar: Bool = true,
        menuBarTemplateOverride: MenuBarTemplate? = nil,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.provider = provider
        self.customName = customName
        self.shortLabel = shortLabel
        self.accentColor = accentColor ?? provider.defaultAccent
        self.planOverride = planOverride
        self.auth = auth
        self.isEnabled = isEnabled
        self.pinnedToMenuBar = pinnedToMenuBar
        self.menuBarTemplateOverride = menuBarTemplateOverride
        self.sortOrder = sortOrder
    }

    public var effectiveShortLabel: String {
        let trimmed = shortLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let name = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return provider.shortCode }
        if name.count <= 4 { return name }
        return String(name.prefix(4))
    }

    public func displayName(privacyMode: Bool) -> String {
        guard privacyMode else { return customName }
        return "\(provider.displayName) #\(sortOrder + 1)"
    }

    public func displayShortLabel(privacyMode: Bool) -> String {
        guard privacyMode else { return effectiveShortLabel }
        return "\(provider.shortCode)\(sortOrder + 1)"
    }
}
