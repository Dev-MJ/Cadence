import SwiftUI
import AIBarCore

struct PopoverDashboardRootView: View {
    let store: AppStore
    let updater: AppUpdater
    let openSettings: () -> Void

    var body: some View {
        let lang = store.settings.language
        VStack(spacing: 0) {
            PopoverHeaderBar(store: store, openSettings: openSettings)

            if updater.updateReadyToInstall {
                Button {
                    updater.checkForUpdates()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.circle.fill")
                        Text(L10n.t(.updateReadyRestart, lang: lang))
                            .font(.system(size: 11.5, weight: .semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.accentColor.opacity(0.16))
                    .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }

            Divider()

            let accounts = store.displayAccounts
            if accounts.isEmpty {
                EmptyAccountsPopoverView(store: store, openSettings: openSettings)
            } else {
                ScrollView {
                    PopoverDashboardContentBody(
                        template: store.settings.popoverTemplate,
                        accounts: accounts,
                        snapshots: store.snapshots,
                        history: store.history,
                        settings: store.settings,
                        focusedAccountId: store.focusedAccountId
                    )
                    .padding(12)
                }
                .frame(maxHeight: 440)
            }

            Divider()
            PopoverFooterBar(store: store, openSettings: openSettings)
        }
        .frame(width: popoverWidth)
        .background(.regularMaterial)
    }

    private var popoverWidth: CGFloat {
        switch store.settings.popoverTemplate {
        case .cardGrid: 420
        case .detailed: 400
        case .compactList: 360
        case .minimal: 320
        }
    }
}

private struct PopoverHeaderBar: View {
    let store: AppStore
    let openSettings: () -> Void

    var body: some View {
        let lang = store.settings.language
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Cadence")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                if store.settings.demoModeEnabled {
                    Text("DEMO")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Color.orange.opacity(0.2))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }
            }

            Spacer()

            // Quick Popover Layout Switcher
            Menu {
                ForEach(PopoverTemplate.allCases) { tpl in
                    Button {
                        store.settings.popoverTemplate = tpl
                    } label: {
                        HStack {
                            Text(L10n.t(tpl.titleKey, lang: lang))
                            if store.settings.popoverTemplate == tpl {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "rectangle.grid.2x2")
                    .font(.system(size: 12))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(L10n.t(.tabTemplates, lang: lang))

            // Used / Remaining quick toggle
            Button {
                store.settings.metricDisplayMode = store.settings.metricDisplayMode == .used ? .remaining : .used
            } label: {
                Text(store.settings.metricDisplayMode == .used ? L10n.t(.used, lang: lang) : L10n.t(.remaining, lang: lang))
                    .font(.system(size: 10.5, weight: .medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Color.primary.opacity(0.08))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Refresh button
            Button {
                Task { await store.refreshAll(force: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .medium))
                    .rotationEffect(.degrees(store.isRefreshing ? 360 : 0))
                    .animation(store.isRefreshing ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default, value: store.isRefreshing)
            }
            .buttonStyle(.plain)
            .help(L10n.t(.refreshNow, lang: lang))

            // Settings
            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12.5))
            }
            .buttonStyle(.plain)
            .help(L10n.t(.settings, lang: lang))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

private struct PopoverFooterBar: View {
    let store: AppStore
    let openSettings: () -> Void

    var body: some View {
        let lang = store.settings.language
        HStack(spacing: 10) {
            if let last = store.lastRefreshDate {
                Text("\(L10n.t(.lastUpdated, lang: lang)) \(last.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                store.settings.privacyMode.toggle()
            } label: {
                Image(systemName: store.settings.privacyMode ? "eye.slash.fill" : "eye")
                    .font(.system(size: 11))
                    .foregroundStyle(store.settings.privacyMode ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .help(L10n.t(.privacyMode, lang: lang))

            Button(L10n.t(.settings, lang: lang), action: openSettings)
                .font(.system(size: 11, weight: .medium))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

            Button(L10n.t(.quit, lang: lang)) {
                NSApp.terminate(nil)
            }
            .font(.system(size: 11, weight: .medium))
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

private struct EmptyAccountsPopoverView: View {
    let store: AppStore
    let openSettings: () -> Void

    var body: some View {
        let lang = store.settings.language
        VStack(spacing: 10) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text(L10n.t(.noAccountsTitle, lang: lang))
                .font(.system(size: 13, weight: .semibold))
            Text(L10n.t(.noAccountsSubtitle, lang: lang))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Button(L10n.t(.scanLocalAccounts, lang: lang)) {
                    store.scanAndAddLocalAccounts()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button(L10n.t(.demoMode, lang: lang)) {
                    store.settings.demoModeEnabled = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(24)
    }
}

// MARK: - Reusable Dashboard Body (used by both real Popover & Settings Live Preview)

struct PopoverDashboardContentBody: View {
    let template: PopoverTemplate
    let accounts: [AccountConfig]
    let snapshots: [UUID: UsageSnapshot]
    let history: [UUID: [UsageHistoryPoint]]
    let settings: AppSettings
    let focusedAccountId: UUID?

    var body: some View {
        switch template {
        case .compactList:
            CompactListDashboardView(accounts: accounts, snapshots: snapshots, settings: settings, focusedAccountId: focusedAccountId)
        case .cardGrid:
            CardGridDashboardView(accounts: accounts, snapshots: snapshots, settings: settings, focusedAccountId: focusedAccountId)
        case .detailed:
            DetailedAnalyticsDashboardView(accounts: accounts, snapshots: snapshots, history: history, settings: settings)
        case .minimal:
            MinimalistDashboardView(accounts: accounts, snapshots: snapshots, settings: settings)
        }
    }
}

// MARK: - Popover Template 1: Compact List

struct CompactListDashboardView: View {
    let accounts: [AccountConfig]
    let snapshots: [UUID: UsageSnapshot]
    let settings: AppSettings
    let focusedAccountId: UUID?

    var body: some View {
        let lang = settings.language
        let mode = settings.metricDisplayMode
        let privacy = settings.privacyMode

        VStack(spacing: 8) {
            ForEach(accounts) { account in
                let snap = snapshots[account.id]
                let primary = snap?.primaryWindow
                let used = primary?.usedPercent ?? 0
                let shown = primary?.displayPercent(mode: mode) ?? 0
                let tint = QuotaSeverity.from(usedPercent: used).color(fallback: account.accentColor)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        ProviderBadgeView(provider: account.provider, accent: account.accentColor, size: 18)
                        Text(account.displayName(privacyMode: privacy))
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Text(snap?.effectivePlanLabel(override: account.planOverride) ?? (account.planOverride?.displayName ?? ""))
                            .font(.system(size: 9.5, weight: .medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(account.accentColor.swiftUIColor.opacity(0.14))
                            .foregroundStyle(account.accentColor.swiftUIColor)
                            .clipShape(Capsule())
                        Spacer()
                        if let snap, snap.health == .authRequired || snap.health == .error {
                            Text(L10n.t(.authNeeded, lang: lang))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.red)
                        } else {
                            Text("\(Int(shown.rounded()))%")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(tint)
                        }
                    }

                    UsageProgressBar(percent: shown, tint: tint, height: 5)

                    HStack(spacing: 8) {
                        if let primary {
                            Text(primary.label)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            if let reset = primary.resetsAt {
                                Text("· \(L10n.t(.resetsIn, lang: lang)) \(TemplateFormatter.resetCountdownText(resetsAt: reset, language: lang))")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if let secondary = snap?.secondaryWindow {
                            Text("\(secondary.label): \(Int(secondary.displayPercent(mode: mode).rounded()))%")
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(9)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(focusedAccountId == account.id ? 0.09 : 0.04))
                )
            }
        }
    }
}

// MARK: - Popover Template 2: Card Grid

struct CardGridDashboardView: View {
    let accounts: [AccountConfig]
    let snapshots: [UUID: UsageSnapshot]
    let settings: AppSettings
    let focusedAccountId: UUID?

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        let lang = settings.language
        let mode = settings.metricDisplayMode
        let privacy = settings.privacyMode

        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(accounts) { account in
                let snap = snapshots[account.id]
                let primary = snap?.primaryWindow
                let secondary = snap?.secondaryWindow
                let used = primary?.usedPercent ?? 0
                let shown = primary?.displayPercent(mode: mode) ?? 0
                let tint = QuotaSeverity.from(usedPercent: used).color(fallback: account.accentColor)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ProviderBadgeView(provider: account.provider, accent: account.accentColor, size: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.displayName(privacyMode: privacy))
                                .font(.system(size: 11.5, weight: .semibold))
                                .lineLimit(1)
                            Text(snap?.effectivePlanLabel(override: account.planOverride) ?? (account.planOverride?.displayName ?? account.provider.displayName))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(account.accentColor.swiftUIColor)
                        }
                        Spacer(minLength: 0)
                    }

                    if let snap, snap.health == .authRequired || snap.health == .error {
                        Text(snap.errorMessage ?? L10n.t(.authNeeded, lang: lang))
                            .font(.system(size: 10))
                            .foregroundStyle(.red)
                            .lineLimit(2)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text("\(Int(shown.rounded()))%")
                                .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(tint)
                            Text(mode == .used ? L10n.t(.used, lang: lang) : L10n.t(.remaining, lang: lang))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }

                        UsageProgressBar(percent: shown, tint: tint, height: 6)

                        if let reset = primary?.resetsAt {
                            HStack(spacing: 3) {
                                Image(systemName: "clock")
                                    .font(.system(size: 9))
                                Text(TemplateFormatter.resetCountdownText(resetsAt: reset, language: lang))
                                    .font(.system(size: 10).monospacedDigit())
                            }
                            .foregroundStyle(.secondary)
                        }

                        if let secondary {
                            Divider()
                            HStack {
                                Text(secondary.label)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(Int(secondary.displayPercent(mode: mode).rounded()))%")
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            }
                        } else if let spend = snap?.spend {
                            Divider()
                            HStack {
                                Text(spend.periodLabel)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(spend.compactFormatted)
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            }
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.primary.opacity(focusedAccountId == account.id ? 0.09 : 0.045))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(account.accentColor.swiftUIColor.opacity(focusedAccountId == account.id ? 0.65 : 0.18), lineWidth: 1)
                        )
                )
            }
        }
    }
}

// MARK: - Popover Template 3: Detailed Analytics

struct DetailedAnalyticsDashboardView: View {
    let accounts: [AccountConfig]
    let snapshots: [UUID: UsageSnapshot]
    let history: [UUID: [UsageHistoryPoint]]
    let settings: AppSettings

    var body: some View {
        let lang = settings.language
        let mode = settings.metricDisplayMode
        let privacy = settings.privacyMode

        VStack(spacing: 10) {
            ForEach(accounts) { account in
                let snap = snapshots[account.id]
                let pts = history[account.id] ?? []

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 7) {
                        ProviderBadgeView(provider: account.provider, accent: account.accentColor, size: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5) {
                                Text(account.displayName(privacyMode: privacy))
                                    .font(.system(size: 12.5, weight: .bold))
                                Text(snap?.effectivePlanLabel(override: account.planOverride) ?? "")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(account.accentColor.swiftUIColor.opacity(0.16))
                                    .foregroundStyle(account.accentColor.swiftUIColor)
                                    .clipShape(Capsule())
                            }
                            if !privacy, let email = snap?.accountEmail, !email.isEmpty {
                                Text(email)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if let pace = snap?.primaryWindow?.paceEstimate() {
                            PaceBadgeView(pace: pace, lang: lang)
                        }
                    }

                    if let snap, !snap.windows.isEmpty {
                        ForEach(snap.windows) { win in
                            let shown = win.displayPercent(mode: mode)
                            let tint = QuotaSeverity.from(usedPercent: win.usedPercent).color(fallback: account.accentColor)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(win.label)
                                        .font(.system(size: 10.5, weight: .medium))
                                    if let detail = win.detailText {
                                        Text(detail)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let reset = win.resetsAt {
                                        Text(TemplateFormatter.resetCountdownText(resetsAt: reset, language: lang))
                                            .font(.system(size: 10).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Text("\(Int(shown.rounded()))%")
                                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                                        .foregroundStyle(tint)
                                }
                                UsageProgressBar(percent: shown, tint: tint, height: 5.5)
                            }
                        }
                    } else if let err = snap?.errorMessage {
                        Text(err)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.red)
                    }

                    if let spend = snap?.spend {
                        HStack {
                            Text("\(L10n.t(.spendLabel, lang: lang)) (\(spend.periodLabel))")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(spend.formattedSpend)
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        }
                    }

                    if pts.count >= 2 {
                        UsageSparklineView(points: pts, tint: account.accentColor.swiftUIColor)
                            .padding(.top, 2)
                    }
                }
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.primary.opacity(0.045))
                )
            }
        }
    }
}

private struct PaceBadgeView: View {
    let pace: PaceEstimate
    let lang: AppLanguage

    var body: some View {
        let (key, color): (L10nKey, Color) = switch pace.status {
        case .fast: (.paceFast, .red)
        case .onTrack: (.paceOnTrack, .orange)
        case .relaxed: (.paceRelaxed, .green)
        }
        Text(L10n.t(key, lang: lang))
            .font(.system(size: 9.5, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

// MARK: - Popover Template 4: Minimalist

struct MinimalistDashboardView: View {
    let accounts: [AccountConfig]
    let snapshots: [UUID: UsageSnapshot]
    let settings: AppSettings

    var body: some View {
        let lang = settings.language
        let mode = settings.metricDisplayMode
        let privacy = settings.privacyMode

        VStack(spacing: 0) {
            ForEach(Array(accounts.enumerated()), id: \.element.id) { idx, account in
                let snap = snapshots[account.id]
                let primary = snap?.primaryWindow
                let used = primary?.usedPercent ?? 0
                let shown = primary?.displayPercent(mode: mode) ?? 0
                let tint = QuotaSeverity.from(usedPercent: used).color(fallback: account.accentColor)

                HStack(spacing: 8) {
                    Circle()
                        .fill(tint)
                        .frame(width: 7, height: 7)
                    Text(account.displayName(privacyMode: privacy))
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    if let reset = primary?.resetsAt {
                        Text(TemplateFormatter.resetCountdownText(resetsAt: reset, language: lang))
                            .font(.system(size: 10.5).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text("\(Int(shown.rounded()))%")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(tint)
                        .frame(width: 38, alignment: .trailing)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)

                if idx < accounts.count - 1 {
                    Divider()
                }
            }
        }
    }
}

extension PopoverTemplate {
    var titleKey: L10nKey {
        switch self {
        case .compactList: .popCompactList
        case .cardGrid: .popCardGrid
        case .detailed: .popDetailed
        case .minimal: .popMinimal
        }
    }

    var descKey: L10nKey {
        switch self {
        case .compactList: .popCompactListDesc
        case .cardGrid: .popCardGridDesc
        case .detailed: .popDetailedDesc
        case .minimal: .popMinimalDesc
        }
    }
}

extension MenuBarTemplate {
    var titleKey: L10nKey {
        switch self {
        case .miniBar: .tplMiniBar
        case .textPercent: .tplTextPercent
        case .ringGauge: .tplRingGauge
        case .dotMetric: .tplDotMetric
        case .timerFocus: .tplTimerFocus
        case .custom: .tplCustom
        }
    }

    var descKey: L10nKey {
        switch self {
        case .miniBar: .tplMiniBarDesc
        case .textPercent: .tplTextPercentDesc
        case .ringGauge: .tplRingGaugeDesc
        case .dotMetric: .tplDotMetricDesc
        case .timerFocus: .tplTimerFocusDesc
        case .custom: .tplCustomDesc
        }
    }
}
