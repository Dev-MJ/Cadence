import AppKit
import AIBarCore

public struct MenuBarAccountItem: Sendable {
    public let account: AccountConfig
    public let snapshot: UsageSnapshot?

    public init(account: AccountConfig, snapshot: UsageSnapshot?) {
        self.account = account
        self.snapshot = snapshot
    }
}

@MainActor
public enum MenuBarImageRenderer {
    private static let barHeight: CGFloat = 22

    public struct RenderedStripResult {
        public let image: NSImage
        public let segmentBounds: [(accountId: UUID, minX: CGFloat, maxX: CGFloat)]
    }

    /// Renders according to `settings.menuBarDisplayMode`:
    /// - `.split`: renders ALL pinned accounts individually side-by-side
    /// - `.combined`: groups pinned accounts by AIProvider (1 item per AI tool; shows highest-usage account + `+N` badge when a tool has multiple accounts)
    public static func renderForMenuBar(
        items: [MenuBarAccountItem],
        settings: AppSettings,
        isDarkMenuBar: Bool,
        now: Date = Date()
    ) -> RenderedStripResult {
        guard !items.isEmpty else {
            return RenderedStripResult(image: renderFallbackLogo(isDarkMenuBar: isDarkMenuBar), segmentBounds: [])
        }
        if settings.menuBarDisplayMode == .combined {
            return renderGroupedByProviderStrip(items: items, settings: settings, isDarkMenuBar: isDarkMenuBar, now: now)
        }
        return renderSplitStrip(items: items, settings: settings, isDarkMenuBar: isDarkMenuBar, now: now)
    }

    public static func renderStrip(
        items: [MenuBarAccountItem],
        settings: AppSettings,
        isDarkMenuBar: Bool,
        now: Date = Date()
    ) -> NSImage {
        renderForMenuBar(items: items, settings: settings, isDarkMenuBar: isDarkMenuBar, now: now).image
    }

    private static func renderGroupedByProviderStrip(
        items: [MenuBarAccountItem],
        settings: AppSettings,
        isDarkMenuBar: Bool,
        now: Date
    ) -> RenderedStripResult {
        // Preserve the user's first-seen provider order
        var providerOrder: [AIProvider] = []
        var grouped: [AIProvider: [MenuBarAccountItem]] = [:]
        for item in items {
            if grouped[item.account.provider] == nil {
                providerOrder.append(item.account.provider)
            }
            grouped[item.account.provider, default: []].append(item)
        }

        var subImages: [(accountId: UUID, image: NSImage)] = []
        for provider in providerOrder {
            guard let group = grouped[provider], !group.isEmpty else { continue }
            if group.count == 1, let only = group.first {
                let tpl = only.account.menuBarTemplateOverride ?? settings.menuBarTemplate
                let img = renderSingle(item: only, template: tpl, settings: settings, isDarkMenuBar: isDarkMenuBar, now: now)
                subImages.append((only.account.id, img))
            } else {
                // Pick highest-usage account in this provider group as representative
                let top = group.max(by: {
                    ($0.snapshot?.primaryWindow?.usedPercent ?? -1) < ($1.snapshot?.primaryWindow?.usedPercent ?? -1)
                }) ?? group[0]
                // Use provider display name as the grouped short label so it clearly represents the whole tool
                var groupedAccount = top.account
                groupedAccount.shortLabel = provider.displayName
                groupedAccount.customName = provider.displayName
                let repItem = MenuBarAccountItem(account: groupedAccount, snapshot: top.snapshot)
                let baseImg = renderSingle(item: repItem, template: settings.menuBarTemplate, settings: settings, isDarkMenuBar: isDarkMenuBar, now: now)
                let badged = appendCountBadge(to: baseImg, extraCount: group.count - 1, isDark: isDarkMenuBar)
                subImages.append((top.account.id, badged))
            }
        }

        return composeHorizontalStrip(subImages: subImages, isDarkMenuBar: isDarkMenuBar)
    }

    private static func renderSplitStrip(
        items: [MenuBarAccountItem],
        settings: AppSettings,
        isDarkMenuBar: Bool,
        now: Date
    ) -> RenderedStripResult {
        let subImages: [(accountId: UUID, image: NSImage)] = items.map { item in
            let template = item.account.menuBarTemplateOverride ?? settings.menuBarTemplate
            let img = renderSingle(
                item: item,
                template: template,
                settings: settings,
                isDarkMenuBar: isDarkMenuBar,
                now: now
            )
            return (item.account.id, img)
        }
        return composeHorizontalStrip(subImages: subImages, isDarkMenuBar: isDarkMenuBar)
    }

    private static func composeHorizontalStrip(
        subImages: [(accountId: UUID, image: NSImage)],
        isDarkMenuBar: Bool
    ) -> RenderedStripResult {
        if subImages.count == 1, let single = subImages.first {
            return RenderedStripResult(
                image: single.image,
                segmentBounds: [(single.accountId, 0, single.image.size.width)]
            )
        }

        let separatorWidth: CGFloat = 9
        let totalWidth = subImages.reduce(0) { $0 + $1.image.size.width }
            + CGFloat(max(0, subImages.count - 1)) * separatorWidth

        var segments: [(accountId: UUID, minX: CGFloat, maxX: CGFloat)] = []
        var cursor: CGFloat = 0
        for (idx, entry) in subImages.enumerated() {
            segments.append((entry.accountId, cursor, cursor + entry.image.size.width))
            cursor += entry.image.size.width + (idx < subImages.count - 1 ? separatorWidth : 0)
        }

        let size = NSSize(width: ceil(totalWidth), height: barHeight)
        let image = NSImage(size: size, flipped: false) { _ in
            var x: CGFloat = 0
            for (idx, entry) in subImages.enumerated() {
                entry.image.draw(at: NSPoint(x: x, y: 0), from: .zero, operation: .sourceOver, fraction: 1.0)
                x += entry.image.size.width
                if idx < subImages.count - 1 {
                    let sepColor = isDarkMenuBar
                        ? NSColor.white.withAlphaComponent(0.24)
                        : NSColor.black.withAlphaComponent(0.18)
                    sepColor.setFill()
                    NSRect(x: x + 4, y: 5, width: 1, height: barHeight - 10).fill()
                    x += separatorWidth
                }
            }
            return true
        }
        image.isTemplate = false
        return RenderedStripResult(image: image, segmentBounds: segments)
    }

    private static func appendCountBadge(to baseImg: NSImage, extraCount: Int, isDark: Bool) -> NSImage {
        let countText = "+\(extraCount)"
        let countAttr = NSAttributedString(
            string: countText,
            attributes: textAttributes(size: 9.5, weight: .semibold, color: secondaryColor(isDark: isDark), monospacedDigits: true)
        )
        let pillW = ceil(countAttr.size().width + 8)
        let totalW = ceil(baseImg.size.width + 2 + pillW + 2)

        let image = NSImage(size: NSSize(width: totalW, height: barHeight), flipped: false) { _ in
            baseImg.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1.0)
            let pillRect = NSRect(x: baseImg.size.width + 1, y: (barHeight - 14) / 2, width: pillW, height: 14)
            trackColor(isDark: isDark).setFill()
            NSBezierPath(roundedRect: pillRect, xRadius: 7, yRadius: 7).fill()
            countAttr.draw(at: NSPoint(
                x: pillRect.midX - countAttr.size().width / 2,
                y: pillRect.midY - countAttr.size().height / 2 - 0.3
            ))
            return true
        }
        image.isTemplate = false
        return image
    }

    public static func renderSingle(
        item: MenuBarAccountItem,
        template: MenuBarTemplate,
        settings: AppSettings,
        isDarkMenuBar: Bool,
        now: Date = Date()
    ) -> NSImage {
        switch template {
        case .miniBar:
            return renderMiniBar(item: item, settings: settings, isDark: isDarkMenuBar)
        case .textPercent:
            return renderTextPercent(item: item, settings: settings, isDark: isDarkMenuBar)
        case .ringGauge:
            return renderRingGauge(item: item, settings: settings, isDark: isDarkMenuBar)
        case .dotMetric:
            return renderDotMetric(item: item, settings: settings, isDark: isDarkMenuBar)
        case .timerFocus:
            return renderTimerFocus(item: item, settings: settings, isDark: isDarkMenuBar, now: now)
        case .custom:
            return renderCustom(item: item, settings: settings, isDark: isDarkMenuBar, now: now)
        }
    }

    // MARK: - Helpers

    private static func primaryColor(isDark: Bool) -> NSColor {
        isDark ? NSColor.white.withAlphaComponent(0.94) : NSColor.black.withAlphaComponent(0.88)
    }

    private static func secondaryColor(isDark: Bool) -> NSColor {
        isDark ? NSColor.white.withAlphaComponent(0.62) : NSColor.black.withAlphaComponent(0.55)
    }

    private static func trackColor(isDark: Bool) -> NSColor {
        isDark ? NSColor.white.withAlphaComponent(0.22) : NSColor.black.withAlphaComponent(0.16)
    }

    private static func accentNSColor(_ color: AccountColor) -> NSColor {
        let c = color.rgb
        return NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1.0)
    }

    private static func severityColor(usedPercent: Double, fallback: AccountColor, health: AccountHealthState?) -> NSColor {
        if health == .authRequired || health == .error {
            return NSColor.systemRed
        }
        switch QuotaSeverity.from(usedPercent: usedPercent) {
        case .critical: return NSColor.systemRed
        case .warning: return NSColor.systemOrange
        case .normal: return accentNSColor(fallback)
        }
    }

    private static func metricText(item: MenuBarAccountItem, mode: MetricDisplayMode) -> String {
        guard let snap = item.snapshot else { return "--" }
        if snap.health == .authRequired { return "!" }
        guard let win = snap.primaryWindow else {
            return snap.spend?.compactFormatted ?? "--"
        }
        return "\(Int(win.displayPercent(mode: mode).rounded()))%"
    }

    private static func fillFraction(window: UsageWindow?, mode: MetricDisplayMode) -> CGFloat {
        guard let window else { return 0 }
        return CGFloat(max(0, min(1, window.displayPercent(mode: mode) / 100.0)))
    }

    private static func drawBadge(code: String, color: NSColor, at origin: NSPoint) {
        let rect = NSRect(x: origin.x, y: origin.y, width: 14, height: 14)
        let path = NSBezierPath(roundedRect: rect, xRadius: 3.5, yRadius: 3.5)
        color.setFill()
        path.fill()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let str = NSAttributedString(string: code, attributes: attrs)
        let sz = str.size()
        str.draw(at: NSPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2 - 0.5))
    }

    private static func textAttributes(size: CGFloat, weight: NSFont.Weight, color: NSColor, monospacedDigits: Bool = false) -> [NSAttributedString.Key: Any] {
        let font = monospacedDigits
            ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : NSFont.systemFont(ofSize: size, weight: weight)
        return [.font: font, .foregroundColor: color]
    }

    // MARK: - 1. Mini Bar (Weekly OFF: 1-tier bar + 5h %, Weekly ON: 2-tier 5h/7d bars + stacked %%)

    private static func renderMiniBar(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool) -> NSImage {
        let label = item.account.displayShortLabel(privacyMode: settings.privacyMode)
        let mode = settings.metricDisplayMode
        let primaryWin = item.snapshot?.primaryWindow
        let secondaryWin = item.snapshot?.secondaryWindow
        let showDual = settings.showWeeklyInMenuBar && secondaryWin != nil && item.snapshot?.health != .authRequired

        let labelAttr = NSAttributedString(string: label, attributes: textAttributes(size: 11, weight: .medium, color: primaryColor(isDark: isDark)))
        let topAttr = NSAttributedString(
            string: metricText(item: item, mode: mode),
            attributes: textAttributes(
                size: showDual ? 8.8 : 11,
                weight: .semibold,
                color: primaryColor(isDark: isDark),
                monospacedDigits: true
            )
        )
        let botAttr: NSAttributedString? = showDual ? secondaryWin.map {
            NSAttributedString(
                string: "\(Int($0.displayPercent(mode: mode).rounded()))%",
                attributes: textAttributes(size: 8.3, weight: .medium, color: secondaryColor(isDark: isDark), monospacedDigits: true)
            )
        } : nil

        let numColW = max(topAttr.size().width, botAttr?.size().width ?? 0)
        let barWidth: CGFloat = 26
        let padding: CGFloat = 3
        let width = padding + 14 + 4 + labelAttr.size().width + 5 + barWidth + 4 + numColW + padding

        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            var x = padding
            let badgeColor = accentNSColor(item.account.accentColor)
            drawBadge(code: item.account.provider.shortCode, color: badgeColor, at: NSPoint(x: x, y: (barHeight - 14) / 2))
            x += 18

            labelAttr.draw(at: NSPoint(x: x, y: (barHeight - labelAttr.size().height) / 2))
            x += labelAttr.size().width + 5

            if showDual, let botAttr {
                // Top bar: primary (5h)
                let topRect = NSRect(x: x, y: 12, width: barWidth, height: 4.5)
                trackColor(isDark: isDark).setFill()
                NSBezierPath(roundedRect: topRect, xRadius: 2, yRadius: 2).fill()

                let topFrac = fillFraction(window: primaryWin, mode: mode)
                let topColor = severityColor(
                    usedPercent: primaryWin?.usedPercent ?? 0,
                    fallback: item.account.accentColor,
                    health: item.snapshot?.health
                )
                topColor.setFill()
                NSBezierPath(roundedRect: NSRect(x: x, y: 12, width: max(topFrac > 0 ? 2.5 : 0, barWidth * topFrac), height: 4.5), xRadius: 2, yRadius: 2).fill()

                // Bottom bar: secondary (7d)
                let botRect = NSRect(x: x, y: 5.5, width: barWidth, height: 3.5)
                trackColor(isDark: isDark).setFill()
                NSBezierPath(roundedRect: botRect, xRadius: 1.75, yRadius: 1.75).fill()

                let botFrac = fillFraction(window: secondaryWin, mode: mode)
                let botColor = severityColor(
                    usedPercent: secondaryWin?.usedPercent ?? 0,
                    fallback: item.account.accentColor,
                    health: item.snapshot?.health
                ).withAlphaComponent(0.75)
                botColor.setFill()
                NSBezierPath(roundedRect: NSRect(x: x, y: 5.5, width: max(botFrac > 0 ? 2 : 0, barWidth * botFrac), height: 3.5), xRadius: 1.75, yRadius: 1.75).fill()

                x += barWidth + 4
                topAttr.draw(at: NSPoint(x: x + (numColW - topAttr.size().width), y: 10.5))
                botAttr.draw(at: NSPoint(x: x + (numColW - botAttr.size().width), y: 1.0))
            } else {
                let barRect = NSRect(x: x, y: (barHeight - 6) / 2, width: barWidth, height: 6)
                trackColor(isDark: isDark).setFill()
                NSBezierPath(roundedRect: barRect, xRadius: 3, yRadius: 3).fill()

                let frac = fillFraction(window: primaryWin, mode: mode)
                let fillColor = severityColor(
                    usedPercent: primaryWin?.usedPercent ?? 0,
                    fallback: item.account.accentColor,
                    health: item.snapshot?.health
                )
                fillColor.setFill()
                let fillRect = NSRect(x: barRect.minX, y: barRect.minY, width: max(frac > 0 ? 3 : 0, barWidth * frac), height: 6)
                NSBezierPath(roundedRect: fillRect, xRadius: 3, yRadius: 3).fill()
                x += barWidth + 4

                topAttr.draw(at: NSPoint(x: x, y: (barHeight - topAttr.size().height) / 2))
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 2. Text Percent

    private static func renderTextPercent(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool) -> NSImage {
        let label = item.account.displayShortLabel(privacyMode: settings.privacyMode)
        let pctStr = metricText(item: item, mode: settings.metricDisplayMode)
        let secondaryStr: String? = (settings.showWeeklyInMenuBar && item.snapshot?.health != .authRequired)
            ? item.snapshot?.secondaryWindow.map { "/\(Int($0.displayPercent(mode: settings.metricDisplayMode).rounded()))%" }
            : nil

        let labelAttr = NSAttributedString(string: label, attributes: textAttributes(size: 11.5, weight: .medium, color: primaryColor(isDark: isDark)))
        let pctColor = severityColor(
            usedPercent: item.snapshot?.primaryWindow?.usedPercent ?? 0,
            fallback: item.account.accentColor,
            health: item.snapshot?.health
        )
        let pctAttr = NSAttributedString(
            string: pctStr,
            attributes: textAttributes(
                size: 11.5,
                weight: .semibold,
                color: (item.snapshot?.primaryWindow?.usedPercent ?? 0) >= 75 ? pctColor : primaryColor(isDark: isDark),
                monospacedDigits: true
            )
        )
        let secAttr: NSAttributedString? = secondaryStr.map {
            let secUsed = item.snapshot?.secondaryWindow?.usedPercent ?? 0
            let secColor = secUsed >= 75
                ? severityColor(usedPercent: secUsed, fallback: item.account.accentColor, health: item.snapshot?.health)
                : secondaryColor(isDark: isDark)
            return NSAttributedString(
                string: $0,
                attributes: textAttributes(size: 10.5, weight: .medium, color: secColor, monospacedDigits: true)
            )
        }

        let padding: CGFloat = 3
        let secExtra = secAttr.map { 1 + $0.size().width } ?? 0
        let width = padding + 14 + 4 + labelAttr.size().width + 4 + pctAttr.size().width + secExtra + padding

        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            var x = padding
            drawBadge(code: item.account.provider.shortCode, color: accentNSColor(item.account.accentColor), at: NSPoint(x: x, y: (barHeight - 14) / 2))
            x += 18
            labelAttr.draw(at: NSPoint(x: x, y: (barHeight - labelAttr.size().height) / 2))
            x += labelAttr.size().width + 4
            pctAttr.draw(at: NSPoint(x: x, y: (barHeight - pctAttr.size().height) / 2))
            if let secAttr {
                x += pctAttr.size().width + 1
                secAttr.draw(at: NSPoint(x: x, y: (barHeight - secAttr.size().height) / 2))
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 3. Ring Gauge (Weekly OFF: Single Ring + 5h %, Weekly ON: Concentric Dual-Ring + Stacked %%)

    private static func renderRingGauge(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool) -> NSImage {
        let mode = settings.metricDisplayMode
        let primaryWin = item.snapshot?.primaryWindow
        let secondaryWin = item.snapshot?.secondaryWindow
        let showDual = settings.showWeeklyInMenuBar && secondaryWin != nil && item.snapshot?.health != .authRequired

        let ringBox: CGFloat = 19
        let padding: CGFloat = 3

        let topText = metricText(item: item, mode: mode)
        let botText: String? = secondaryWin.map { "\(Int($0.displayPercent(mode: mode).rounded()))%" }

        let topAttr = NSAttributedString(
            string: topText,
            attributes: textAttributes(
                size: showDual ? 9.0 : 10.5,
                weight: .semibold,
                color: primaryColor(isDark: isDark),
                monospacedDigits: true
            )
        )
        let botAttr: NSAttributedString? = showDual ? botText.map {
            NSAttributedString(
                string: $0,
                attributes: textAttributes(
                    size: 8.5,
                    weight: .medium,
                    color: secondaryColor(isDark: isDark),
                    monospacedDigits: true
                )
            )
        } : nil

        let textColWidth = max(topAttr.size().width, botAttr?.size().width ?? 0)
        let width = padding + ringBox + 4 + textColWidth + padding

        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            let center = NSPoint(x: padding + ringBox / 2, y: barHeight / 2)

            if showDual, let botAttr {
                // Outer ring: Primary (5h Session)
                let outerRadius: CGFloat = 7.7
                let outerWidth: CGFloat = 2.1
                let outerTrack = NSBezierPath()
                outerTrack.appendArc(withCenter: center, radius: outerRadius, startAngle: 0, endAngle: 360)
                outerTrack.lineWidth = outerWidth
                trackColor(isDark: isDark).setStroke()
                outerTrack.stroke()

                let primaryFrac = fillFraction(window: primaryWin, mode: mode)
                if primaryFrac > 0 {
                    let outerArc = NSBezierPath()
                    outerArc.appendArc(
                        withCenter: center,
                        radius: outerRadius,
                        startAngle: 90,
                        endAngle: 90 - 360 * primaryFrac,
                        clockwise: true
                    )
                    outerArc.lineWidth = outerWidth
                    outerArc.lineCapStyle = .round
                    let outerColor = severityColor(
                        usedPercent: primaryWin?.usedPercent ?? 0,
                        fallback: item.account.accentColor,
                        health: item.snapshot?.health
                    )
                    outerColor.setStroke()
                    outerArc.stroke()
                }

                // Inner ring: Secondary (7d Weekly)
                let innerRadius: CGFloat = 4.4
                let innerWidth: CGFloat = 1.85
                let innerTrack = NSBezierPath()
                innerTrack.appendArc(withCenter: center, radius: innerRadius, startAngle: 0, endAngle: 360)
                innerTrack.lineWidth = innerWidth
                trackColor(isDark: isDark).withAlphaComponent(isDark ? 0.17 : 0.12).setStroke()
                innerTrack.stroke()

                let secondaryFrac = fillFraction(window: secondaryWin, mode: mode)
                if secondaryFrac > 0 {
                    let innerArc = NSBezierPath()
                    innerArc.appendArc(
                        withCenter: center,
                        radius: innerRadius,
                        startAngle: 90,
                        endAngle: 90 - 360 * secondaryFrac,
                        clockwise: true
                    )
                    innerArc.lineWidth = innerWidth
                    innerArc.lineCapStyle = .round
                    let secUsed = secondaryWin?.usedPercent ?? 0
                    let innerBase = severityColor(
                        usedPercent: secUsed,
                        fallback: item.account.accentColor,
                        health: item.snapshot?.health
                    )
                    let innerColor = secUsed >= 75 ? innerBase : innerBase.blended(withFraction: 0.28, of: isDark ? .white : .black) ?? innerBase
                    innerColor.withAlphaComponent(0.88).setStroke()
                    innerArc.stroke()
                }

                // Tiny center dot indicating provider accent color
                let dotR: CGFloat = 1.45
                accentNSColor(item.account.accentColor).setFill()
                NSBezierPath(ovalIn: NSRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2)).fill()

                // Stacked right-aligned percentages: top = 5h, bottom = weekly
                let colStartX = padding + ringBox + 4
                let topX = colStartX + (textColWidth - topAttr.size().width)
                topAttr.draw(at: NSPoint(x: topX, y: 10.5))
                let botX = colStartX + (textColWidth - botAttr.size().width)
                botAttr.draw(at: NSPoint(x: botX, y: 1.0))
            } else {
                // Weekly OFF (or single-window API plan): single ring + provider initial + single 5h %
                let radius: CGFloat = 6.8
                let trackPath = NSBezierPath()
                trackPath.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
                trackPath.lineWidth = 2.3
                trackColor(isDark: isDark).setStroke()
                trackPath.stroke()

                let frac = fillFraction(window: primaryWin, mode: mode)
                if frac > 0 {
                    let arcPath = NSBezierPath()
                    arcPath.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - 360 * frac, clockwise: true)
                    arcPath.lineWidth = 2.3
                    arcPath.lineCapStyle = .round
                    let ringColor = severityColor(
                        usedPercent: primaryWin?.usedPercent ?? 0,
                        fallback: item.account.accentColor,
                        health: item.snapshot?.health
                    )
                    ringColor.setStroke()
                    arcPath.stroke()
                }

                let codeAttr = NSAttributedString(
                    string: item.account.provider.shortCode,
                    attributes: textAttributes(size: 7.5, weight: .bold, color: primaryColor(isDark: isDark))
                )
                let codeSz = codeAttr.size()
                codeAttr.draw(at: NSPoint(x: center.x - codeSz.width / 2, y: center.y - codeSz.height / 2 - 0.3))

                topAttr.draw(at: NSPoint(x: padding + ringBox + 4, y: (barHeight - topAttr.size().height) / 2))
            }

            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 5. Dot & Metric

    private static func renderDotMetric(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool) -> NSImage {
        let label = item.account.displayShortLabel(privacyMode: settings.privacyMode)
        let pctStr = metricText(item: item, mode: settings.metricDisplayMode)
        let secStr: String? = (settings.showWeeklyInMenuBar && item.snapshot?.health != .authRequired)
            ? item.snapshot?.secondaryWindow.map { "/\(Int($0.displayPercent(mode: settings.metricDisplayMode).rounded()))%" }
            : nil

        let labelAttr = NSAttributedString(string: label, attributes: textAttributes(size: 11.5, weight: .medium, color: primaryColor(isDark: isDark)))
        let pctAttr = NSAttributedString(string: pctStr, attributes: textAttributes(size: 11.5, weight: .semibold, color: primaryColor(isDark: isDark), monospacedDigits: true))
        let secAttr: NSAttributedString? = secStr.map {
            NSAttributedString(string: $0, attributes: textAttributes(size: 10.5, weight: .medium, color: secondaryColor(isDark: isDark), monospacedDigits: true))
        }

        let dotSize: CGFloat = 7.5
        let padding: CGFloat = 3
        let secExtra = secAttr.map { 1 + $0.size().width } ?? 0
        let width = padding + dotSize + 5 + labelAttr.size().width + 4 + pctAttr.size().width + secExtra + padding

        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            let used = item.snapshot?.primaryWindow?.usedPercent ?? 0
            let dotColor: NSColor
            if item.snapshot?.health == .authRequired || item.snapshot?.health == .error {
                dotColor = .systemRed
            } else {
                switch QuotaSeverity.from(usedPercent: used) {
                case .critical: dotColor = .systemRed
                case .warning: dotColor = .systemOrange
                case .normal: dotColor = .systemGreen
                }
            }
            dotColor.setFill()
            NSBezierPath(ovalIn: NSRect(x: padding, y: (barHeight - dotSize) / 2, width: dotSize, height: dotSize)).fill()

            var x = padding + dotSize + 5
            labelAttr.draw(at: NSPoint(x: x, y: (barHeight - labelAttr.size().height) / 2))
            x += labelAttr.size().width + 4
            pctAttr.draw(at: NSPoint(x: x, y: (barHeight - pctAttr.size().height) / 2))
            if let secAttr {
                x += pctAttr.size().width + 1
                secAttr.draw(at: NSPoint(x: x, y: (barHeight - secAttr.size().height) / 2))
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 5. Timer Focus

    private static func renderTimerFocus(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool, now: Date) -> NSImage {
        let label = item.account.displayShortLabel(privacyMode: settings.privacyMode)
        let pctStr = metricText(item: item, mode: settings.metricDisplayMode)
        let secStr: String? = (settings.showWeeklyInMenuBar && item.snapshot?.health != .authRequired)
            ? item.snapshot?.secondaryWindow.map { "/\(Int($0.displayPercent(mode: settings.metricDisplayMode).rounded()))%" }
            : nil
        let reset = TemplateFormatter.resetCountdownText(resetsAt: item.snapshot?.primaryWindow?.resetsAt, language: settings.language, now: now)

        let labelAttr = NSAttributedString(string: label, attributes: textAttributes(size: 11, weight: .medium, color: primaryColor(isDark: isDark)))
        let pctAttr = NSAttributedString(string: pctStr, attributes: textAttributes(size: 11, weight: .semibold, color: primaryColor(isDark: isDark), monospacedDigits: true))
        let secAttr: NSAttributedString? = secStr.map {
            NSAttributedString(string: $0, attributes: textAttributes(size: 10, weight: .medium, color: secondaryColor(isDark: isDark), monospacedDigits: true))
        }
        let resetAttr = NSAttributedString(
            string: reset.isEmpty ? "" : "· \(reset)",
            attributes: textAttributes(size: 10, weight: .regular, color: secondaryColor(isDark: isDark), monospacedDigits: true)
        )

        let padding: CGFloat = 3
        let secExtra = secAttr.map { 1 + $0.size().width } ?? 0
        let resetExtra = reset.isEmpty ? 0 : (3 + resetAttr.size().width)
        let width = padding + 14 + 4 + labelAttr.size().width + 4 + pctAttr.size().width + secExtra + resetExtra + padding

        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            var x = padding
            drawBadge(code: item.account.provider.shortCode, color: accentNSColor(item.account.accentColor), at: NSPoint(x: x, y: (barHeight - 14) / 2))
            x += 18
            labelAttr.draw(at: NSPoint(x: x, y: (barHeight - labelAttr.size().height) / 2))
            x += labelAttr.size().width + 4
            pctAttr.draw(at: NSPoint(x: x, y: (barHeight - pctAttr.size().height) / 2))
            x += pctAttr.size().width
            if let secAttr {
                x += 1
                secAttr.draw(at: NSPoint(x: x, y: (barHeight - secAttr.size().height) / 2))
                x += secAttr.size().width
            }
            if !reset.isEmpty {
                x += 3
                resetAttr.draw(at: NSPoint(x: x, y: (barHeight - resetAttr.size().height) / 2))
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 7. Custom Format

    private static func renderCustom(item: MenuBarAccountItem, settings: AppSettings, isDark: Bool, now: Date) -> NSImage {
        let rendered = TemplateFormatter.format(
            pattern: settings.customMenuBarFormat,
            account: item.account,
            snapshot: item.snapshot,
            settings: settings,
            now: now
        )
        let text = rendered.isEmpty ? item.account.displayShortLabel(privacyMode: settings.privacyMode) : rendered
        let attr = NSAttributedString(
            string: text,
            attributes: textAttributes(size: 11.5, weight: .medium, color: primaryColor(isDark: isDark), monospacedDigits: true)
        )
        let padding: CGFloat = 4
        let size = NSSize(width: ceil(attr.size().width + padding * 2), height: barHeight)
        let image = NSImage(size: size, flipped: false) { _ in
            attr.draw(at: NSPoint(x: padding, y: (barHeight - attr.size().height) / 2))
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - Fallback Icon

    private static func renderFallbackLogo(isDarkMenuBar: Bool) -> NSImage {
        let attr = NSAttributedString(
            string: "Cadence",
            attributes: textAttributes(size: 11.5, weight: .semibold, color: primaryColor(isDark: isDarkMenuBar))
        )
        let width = 14 + 5 + attr.size().width + 6
        let image = NSImage(size: NSSize(width: ceil(width), height: barHeight), flipped: false) { _ in
            drawBadge(code: "C", color: NSColor(srgbRed: 0.17, green: 0.78, blue: 0.56, alpha: 1), at: NSPoint(x: 3, y: (barHeight - 14) / 2))
            attr.draw(at: NSPoint(x: 22, y: (barHeight - attr.size().height) / 2))
            return true
        }
        image.isTemplate = false
        return image
    }
}
