import Foundation

public enum MenuBarTemplate: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case miniBar = "mini_bar"
    case textPercent = "text_percent"
    case ringGauge = "ring_gauge"
    case dotMetric = "dot_metric"
    case timerFocus = "timer_focus"
    case custom = "custom"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "dual_window" {
            self = .miniBar
            return
        }
        guard let value = MenuBarTemplate(rawValue: raw) else {
            self = .miniBar
            return
        }
        self = value
    }
}

public enum MenuBarDisplayMode: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case combined
    case split

    public var id: String { rawValue }
}

public enum PopoverTemplate: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case compactList = "compact_list"
    case cardGrid = "card_grid"
    case detailed = "detailed"
    case minimal = "minimal"

    public var id: String { rawValue }
}

public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case system
    case korean
    case english

    public var id: String { rawValue }

    public var resolvedIsKorean: Bool {
        switch self {
        case .korean:
            return true
        case .english:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.lowercased().hasPrefix("ko")
        }
    }
}

public enum UpdateChannel: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case stable
    case beta

    public var id: String { rawValue }
}

public struct AppSettings: Codable, Sendable, Equatable, Hashable {
    public var language: AppLanguage
    public var menuBarDisplayMode: MenuBarDisplayMode
    public var menuBarTemplate: MenuBarTemplate
    public var customMenuBarFormat: String
    public var popoverTemplate: PopoverTemplate
    public var metricDisplayMode: MetricDisplayMode
    public var showWeeklyInMenuBar: Bool
    public var refreshIntervalMinutes: Int
    public var notificationsEnabled: Bool
    public var warningThresholdPercent: Int
    public var criticalThresholdPercent: Int
    public var notifyOnReset: Bool
    public var launchAtLogin: Bool
    public var privacyMode: Bool
    public var demoModeEnabled: Bool
    public var autoCheckUpdates: Bool
    public var autoDownloadUpdates: Bool
    public var updateChannel: UpdateChannel

    public init(
        language: AppLanguage = .system,
        menuBarDisplayMode: MenuBarDisplayMode = .split,
        menuBarTemplate: MenuBarTemplate = .miniBar,
        customMenuBarFormat: String = "{dot} {short} {5h}% ({reset})",
        popoverTemplate: PopoverTemplate = .cardGrid,
        metricDisplayMode: MetricDisplayMode = .used,
        showWeeklyInMenuBar: Bool = true,
        refreshIntervalMinutes: Int = 5,
        notificationsEnabled: Bool = true,
        warningThresholdPercent: Int = 75,
        criticalThresholdPercent: Int = 90,
        notifyOnReset: Bool = true,
        launchAtLogin: Bool = false,
        privacyMode: Bool = false,
        demoModeEnabled: Bool = false,
        autoCheckUpdates: Bool = true,
        autoDownloadUpdates: Bool = true,
        updateChannel: UpdateChannel = .stable
    ) {
        self.language = language
        self.menuBarDisplayMode = menuBarDisplayMode
        self.menuBarTemplate = menuBarTemplate
        self.customMenuBarFormat = customMenuBarFormat
        self.popoverTemplate = popoverTemplate
        self.metricDisplayMode = metricDisplayMode
        self.showWeeklyInMenuBar = showWeeklyInMenuBar
        self.refreshIntervalMinutes = refreshIntervalMinutes
        self.notificationsEnabled = notificationsEnabled
        self.warningThresholdPercent = warningThresholdPercent
        self.criticalThresholdPercent = criticalThresholdPercent
        self.notifyOnReset = notifyOnReset
        self.launchAtLogin = launchAtLogin
        self.privacyMode = privacyMode
        self.demoModeEnabled = demoModeEnabled
        self.autoCheckUpdates = autoCheckUpdates
        self.autoDownloadUpdates = autoDownloadUpdates
        self.updateChannel = updateChannel
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        self.language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? d.language
        self.menuBarDisplayMode = try c.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarDisplayMode) ?? d.menuBarDisplayMode
        self.menuBarTemplate = try c.decodeIfPresent(MenuBarTemplate.self, forKey: .menuBarTemplate) ?? d.menuBarTemplate
        self.customMenuBarFormat = try c.decodeIfPresent(String.self, forKey: .customMenuBarFormat) ?? d.customMenuBarFormat
        self.popoverTemplate = try c.decodeIfPresent(PopoverTemplate.self, forKey: .popoverTemplate) ?? d.popoverTemplate
        self.metricDisplayMode = try c.decodeIfPresent(MetricDisplayMode.self, forKey: .metricDisplayMode) ?? d.metricDisplayMode
        self.showWeeklyInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .showWeeklyInMenuBar) ?? d.showWeeklyInMenuBar
        self.refreshIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .refreshIntervalMinutes) ?? d.refreshIntervalMinutes
        self.notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? d.notificationsEnabled
        self.warningThresholdPercent = try c.decodeIfPresent(Int.self, forKey: .warningThresholdPercent) ?? d.warningThresholdPercent
        self.criticalThresholdPercent = try c.decodeIfPresent(Int.self, forKey: .criticalThresholdPercent) ?? d.criticalThresholdPercent
        self.notifyOnReset = try c.decodeIfPresent(Bool.self, forKey: .notifyOnReset) ?? d.notifyOnReset
        self.launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? d.launchAtLogin
        self.privacyMode = try c.decodeIfPresent(Bool.self, forKey: .privacyMode) ?? d.privacyMode
        self.demoModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .demoModeEnabled) ?? d.demoModeEnabled
        self.autoCheckUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckUpdates) ?? d.autoCheckUpdates
        self.autoDownloadUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoDownloadUpdates) ?? d.autoDownloadUpdates
        self.updateChannel = try c.decodeIfPresent(UpdateChannel.self, forKey: .updateChannel) ?? d.updateChannel
    }
}

public struct PersistedAppConfig: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var accounts: [AccountConfig]
    public var settings: AppSettings

    public init(schemaVersion: Int = 1, accounts: [AccountConfig] = [], settings: AppSettings = AppSettings()) {
        self.schemaVersion = schemaVersion
        self.accounts = accounts
        self.settings = settings
    }
}
