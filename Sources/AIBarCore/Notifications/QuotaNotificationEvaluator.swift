import Foundation

public struct QuotaAlertEvent: Sendable, Equatable, Identifiable {
    public var id: String
    public var accountId: UUID
    public var title: String
    public var body: String
    public var isCritical: Bool

    public init(id: String, accountId: UUID, title: String, body: String, isCritical: Bool) {
        self.id = id
        self.accountId = accountId
        self.title = title
        self.body = body
        self.isCritical = isCritical
    }
}

public struct QuotaNotificationEvaluator: Sendable {
    private var deliveredKeys: Set<String>

    public init(deliveredKeys: Set<String> = []) {
        self.deliveredKeys = deliveredKeys
    }

    public mutating func evaluate(
        account: AccountConfig,
        previous: UsageSnapshot?,
        current: UsageSnapshot,
        settings: AppSettings
    ) -> [QuotaAlertEvent] {
        guard settings.notificationsEnabled, current.health == .ok else { return [] }
        let isKo = settings.language.resolvedIsKorean
        let name = account.displayName(privacyMode: settings.privacyMode)
        var events: [QuotaAlertEvent] = []

        for window in current.windows {
            let resetTag = window.resetsAt.map { "\(Int($0.timeIntervalSince1970 / 300))" } ?? "none"
            let prevWindow = previous?.windows.first(where: { $0.id == window.id })

            // 1. Critical threshold
            let critThreshold = Double(settings.criticalThresholdPercent)
            if window.usedPercent >= critThreshold {
                let key = "\(account.id.uuidString)|\(window.id)|crit|\(resetTag)"
                if !deliveredKeys.contains(key) {
                    deliveredKeys.insert(key)
                    let pct = Int(window.usedPercent.rounded())
                    events.append(QuotaAlertEvent(
                        id: key,
                        accountId: account.id,
                        title: isKo ? "[\(name)] 사용량 위험 (\(pct)%)" : "[\(name)] Critical Usage (\(pct)%)",
                        body: isKo ? "\(window.label) 한도의 \(pct)%를 사용했습니다." : "\(window.label) reached \(pct)% used.",
                        isCritical: true
                    ))
                }
            } else {
                // 2. Warning threshold
                let warnThreshold = Double(settings.warningThresholdPercent)
                if window.usedPercent >= warnThreshold {
                    let key = "\(account.id.uuidString)|\(window.id)|warn|\(resetTag)"
                    if !deliveredKeys.contains(key) {
                        deliveredKeys.insert(key)
                        let pct = Int(window.usedPercent.rounded())
                        events.append(QuotaAlertEvent(
                            id: key,
                            accountId: account.id,
                            title: isKo ? "[\(name)] 사용량 주의 (\(pct)%)" : "[\(name)] High Usage (\(pct)%)",
                            body: isKo ? "\(window.label) 한도의 \(pct)%를 사용했습니다." : "\(window.label) reached \(pct)% used.",
                            isCritical: false
                        ))
                    }
                }
            }

            // 3. Quota reset detection (dropped sharply from >= 50% down to <= 10%)
            if settings.notifyOnReset, let prev = prevWindow,
               prev.usedPercent >= 50, window.usedPercent <= 10 {
                let key = "\(account.id.uuidString)|\(window.id)|reset|\(resetTag)"
                if !deliveredKeys.contains(key) {
                    deliveredKeys.insert(key)
                    events.append(QuotaAlertEvent(
                        id: key,
                        accountId: account.id,
                        title: isKo ? "[\(name)] 쿼터 리셋 완료" : "[\(name)] Quota Reset",
                        body: isKo ? "\(window.label) 사용량이 초기화되었습니다." : "\(window.label) has reset and is ready to use.",
                        isCritical: false
                    ))
                }
            }
        }

        // Prevent unbounded growth
        if deliveredKeys.count > 500 {
            deliveredKeys.removeAll()
        }

        return events
    }
}
