import Foundation

public enum WindowKind: String, Codable, Sendable, Equatable, Hashable {
    case session5h
    case weekly7d
    case monthly30d
    case modelScoped
    case creditBalance
    case apiSpend
}

public struct UsageWindow: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var kind: WindowKind
    public var label: String
    /// Percentage used in 0...100
    public var usedPercent: Double
    public var resetsAt: Date?
    public var windowDurationSeconds: TimeInterval?
    public var detailText: String?

    public init(
        id: String,
        kind: WindowKind,
        label: String,
        usedPercent: Double,
        resetsAt: Date? = nil,
        windowDurationSeconds: TimeInterval? = nil,
        detailText: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.label = label
        self.usedPercent = min(max(usedPercent, 0), 100)
        self.resetsAt = resetsAt
        self.windowDurationSeconds = windowDurationSeconds
        self.detailText = detailText
    }

    public var remainingPercent: Double {
        max(0, min(100, 100 - usedPercent))
    }

    public func displayPercent(mode: MetricDisplayMode) -> Double {
        switch mode {
        case .used: usedPercent
        case .remaining: remainingPercent
        }
    }

    public func paceEstimate(now: Date = Date()) -> PaceEstimate? {
        guard let resetsAt,
              let duration = windowDurationSeconds,
              duration > 0 else { return nil }
        let remaining = resetsAt.timeIntervalSince(now)
        guard remaining > 0, remaining < duration else { return nil }
        let elapsed = duration - remaining
        let elapsedRatio = elapsed / duration
        guard elapsedRatio >= 0.03 else { return nil }
        let expectedPercentAtCurrentRate = usedPercent / elapsedRatio
        let ratio = expectedPercentAtCurrentRate / 100.0
        let status: PaceStatus
        if ratio >= 1.15 {
            status = .fast
        } else if ratio >= 0.85 {
            status = .onTrack
        } else {
            status = .relaxed
        }
        return PaceEstimate(projectedEndPercent: min(expectedPercentAtCurrentRate, 999), status: status)
    }
}

public enum PaceStatus: String, Codable, Sendable, Equatable, Hashable {
    case relaxed
    case onTrack
    case fast
}

public struct PaceEstimate: Codable, Sendable, Equatable, Hashable {
    public var projectedEndPercent: Double
    public var status: PaceStatus

    public init(projectedEndPercent: Double, status: PaceStatus) {
        self.projectedEndPercent = projectedEndPercent
        self.status = status
    }
}

public struct SpendSummary: Codable, Sendable, Equatable, Hashable {
    public var currencyCode: String
    public var spentAmount: Double
    public var limitAmount: Double?
    public var remainingBalance: Double?
    public var periodLabel: String

    public init(
        currencyCode: String = "USD",
        spentAmount: Double,
        limitAmount: Double? = nil,
        remainingBalance: Double? = nil,
        periodLabel: String = "MTD"
    ) {
        self.currencyCode = currencyCode
        self.spentAmount = spentAmount
        self.limitAmount = limitAmount
        self.remainingBalance = remainingBalance
        self.periodLabel = periodLabel
    }

    public var formattedSpend: String {
        let symbol = currencyCode.uppercased() == "USD" ? "$" : "\(currencyCode) "
        if let limitAmount, limitAmount > 0 {
            return String(format: "%@%.2f / %@%.2f", symbol, spentAmount, symbol, limitAmount)
        }
        if let remainingBalance {
            return String(format: "%@%.2f left", symbol, remainingBalance)
        }
        return String(format: "%@%.2f", symbol, spentAmount)
    }

    public var compactFormatted: String {
        let symbol = currencyCode.uppercased() == "USD" ? "$" : "\(currencyCode)"
        if let remainingBalance {
            return String(format: "%@%.1f", symbol, remainingBalance)
        }
        return String(format: "%@%.1f", symbol, spentAmount)
    }
}

public enum AccountHealthState: String, Codable, Sendable, Equatable, Hashable {
    case ok
    case stale
    case authRequired
    case error
    case loading
}

public struct UsageSnapshot: Codable, Sendable, Equatable, Hashable {
    public var accountId: UUID
    public var provider: AIProvider
    public var detectedPlan: PlanTier?
    public var detectedPlanRaw: String?
    public var accountEmail: String?
    public var organizationName: String?
    public var sourceDescription: String
    public var windows: [UsageWindow]
    public var spend: SpendSummary?
    public var fetchedAt: Date
    public var health: AccountHealthState
    public var errorMessage: String?

    public init(
        accountId: UUID,
        provider: AIProvider,
        detectedPlan: PlanTier? = nil,
        detectedPlanRaw: String? = nil,
        accountEmail: String? = nil,
        organizationName: String? = nil,
        sourceDescription: String = "",
        windows: [UsageWindow] = [],
        spend: SpendSummary? = nil,
        fetchedAt: Date = Date(),
        health: AccountHealthState = .ok,
        errorMessage: String? = nil
    ) {
        self.accountId = accountId
        self.provider = provider
        self.detectedPlan = detectedPlan
        self.detectedPlanRaw = detectedPlanRaw
        self.accountEmail = accountEmail
        self.organizationName = organizationName
        self.sourceDescription = sourceDescription
        self.windows = windows
        self.spend = spend
        self.fetchedAt = fetchedAt
        self.health = health
        self.errorMessage = errorMessage
    }

    public var primaryWindow: UsageWindow? {
        windows.first(where: { $0.kind == .session5h }) ?? windows.first
    }

    public var secondaryWindow: UsageWindow? {
        if let weekly = windows.first(where: { $0.kind == .weekly7d || $0.kind == .monthly30d }) {
            if weekly.id != primaryWindow?.id { return weekly }
        }
        return windows.dropFirst().first
    }

    public var maxUsedPercent: Double {
        windows.map(\.usedPercent).max() ?? 0
    }

    public func effectivePlanLabel(override: PlanTier?) -> String {
        if let override { return override.displayName }
        if let detectedPlan { return detectedPlan.displayName }
        if let detectedPlanRaw, !detectedPlanRaw.isEmpty { return detectedPlanRaw }
        return "Standard"
    }
}

public struct UsageHistoryPoint: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: Date { timestamp }
    public var timestamp: Date
    public var primaryUsedPercent: Double
    public var secondaryUsedPercent: Double?

    public init(timestamp: Date, primaryUsedPercent: Double, secondaryUsedPercent: Double? = nil) {
        self.timestamp = timestamp
        self.primaryUsedPercent = primaryUsedPercent
        self.secondaryUsedPercent = secondaryUsedPercent
    }
}

public enum MetricDisplayMode: String, CaseIterable, Codable, Sendable, Identifiable, Equatable, Hashable {
    case used
    case remaining

    public var id: String { rawValue }
}

public enum QuotaSeverity: Sendable, Equatable {
    case normal
    case warning
    case critical

    public static func from(usedPercent: Double) -> QuotaSeverity {
        if usedPercent >= 90 { return .critical }
        if usedPercent >= 75 { return .warning }
        return .normal
    }
}
