import Foundation

public enum TemplateFormatter {
    public static let availableTokens: [(token: String, ko: String, en: String)] = [
        ("{name}", "커스텀 이름", "Custom name"),
        ("{short}", "짧은 별칭", "Short alias"),
        ("{provider}", "서비스명", "Provider"),
        ("{plan}", "플랜", "Plan tier"),
        ("{used}", "메인 사용률", "Primary used %"),
        ("{remaining}", "메인 잔여율", "Primary remaining %"),
        ("{5h}", "5시간 사용률", "5h used %"),
        ("{5h_rem}", "5시간 잔여율", "5h remaining %"),
        ("{wk}", "주간 사용률", "Weekly used %"),
        ("{wk_rem}", "주간 잔여율", "Weekly remaining %"),
        ("{reset}", "리셋 남은 시간", "Reset countdown"),
        ("{cost}", "비용/잔액", "Spend / Balance"),
        ("{dot}", "상태 점", "Status dot")
    ]

    public static func format(
        pattern: String,
        account: AccountConfig,
        snapshot: UsageSnapshot?,
        settings: AppSettings,
        now: Date = Date()
    ) -> String {
        let isKo = settings.language.resolvedIsKorean
        let name = account.displayName(privacyMode: settings.privacyMode)
        let short = account.displayShortLabel(privacyMode: settings.privacyMode)
        let plan = snapshot?.effectivePlanLabel(override: account.planOverride) ?? (account.planOverride?.displayName ?? "-")

        let primary = snapshot?.primaryWindow
        let secondary = snapshot?.secondaryWindow

        let primaryUsed = primary.map { "\(Int($0.usedPercent.rounded()))" } ?? "--"
        let primaryRem = primary.map { "\(Int($0.remainingPercent.rounded()))" } ?? "--"
        let weeklyUsed = secondary.map { "\(Int($0.usedPercent.rounded()))" } ?? "--"
        let weeklyRem = secondary.map { "\(Int($0.remainingPercent.rounded()))" } ?? "--"

        let resetStr: String
        if let resetDate = primary?.resetsAt {
            let delta = resetDate.timeIntervalSince(now)
            resetStr = delta > 0 ? ParsingHelpers.formatDurationShort(delta, korean: isKo) : (isKo ? "곧" : "soon")
        } else {
            resetStr = "--"
        }

        let costStr = snapshot?.spend?.compactFormatted ?? "--"
        let severity = QuotaSeverity.from(usedPercent: primary?.usedPercent ?? 0)
        let dot: String
        if snapshot?.health == .authRequired || snapshot?.health == .error {
            dot = "!"
        } else {
            switch severity {
            case .normal: dot = "●"
            case .warning: dot = "◐"
            case .critical: dot = "▲"
            }
        }

        var result = pattern
        let replacements: [(String, String)] = [
            ("{name}", name),
            ("{short}", short),
            ("{provider}", account.provider.displayName),
            ("{plan}", plan),
            ("{used}", primaryUsed),
            ("{remaining}", primaryRem),
            ("{5h}", primaryUsed),
            ("{5h_rem}", primaryRem),
            ("{wk}", weeklyUsed),
            ("{wk_rem}", weeklyRem),
            ("{reset}", resetStr),
            ("{cost}", costStr),
            ("{dot}", dot)
        ]

        for (token, value) in replacements {
            result = result.replacingOccurrences(of: token, with: value)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func resetCountdownText(resetsAt: Date?, language: AppLanguage, now: Date = Date()) -> String {
        guard let resetsAt else { return "" }
        let delta = resetsAt.timeIntervalSince(now)
        if delta <= 0 {
            return L10n.t(.resetSoon, lang: language)
        }
        return ParsingHelpers.formatDurationShort(delta, korean: language.resolvedIsKorean)
    }
}
