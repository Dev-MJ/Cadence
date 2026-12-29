import SwiftUI
import AIBarCore

struct SettingsWindowView: View {
    let store: AppStore
    let updater: AppUpdater

    var body: some View {
        let lang = store.settings.language
        TabView {
            GeneralSettingsTab(store: store)
                .tabItem {
                    Label(L10n.t(.tabGeneral, lang: lang), systemImage: "gearshape")
                }

            AccountsSettingsTab(store: store)
                .tabItem {
                    Label(L10n.t(.tabAccounts, lang: lang), systemImage: "person.2")
                }

            TemplatesSettingsTab(store: store)
                .tabItem {
                    Label(L10n.t(.tabTemplates, lang: lang), systemImage: "paintbrush")
                }

            NotificationsSettingsTab(store: store)
                .tabItem {
                    Label(L10n.t(.tabNotifications, lang: lang), systemImage: "bell.badge")
                }

            UpdatesSettingsTab(store: store, updater: updater)
                .tabItem {
                    Label(L10n.t(.tabUpdates, lang: lang), systemImage: "arrow.triangle.2.circlepath")
                }
        }
        .frame(width: 660, height: 520)
    }
}

// MARK: - 1. General Tab

private struct GeneralSettingsTab: View {
    @Bindable var store: AppStore

    var body: some View {
        let lang = store.settings.language
        Form {
            Section {
                Picker(L10n.t(.languageLabel, lang: lang), selection: $store.settings.language) {
                    Text(L10n.t(.langSystem, lang: lang)).tag(AppLanguage.system)
                    Text(L10n.t(.langKorean, lang: lang)).tag(AppLanguage.korean)
                    Text(L10n.t(.langEnglish, lang: lang)).tag(AppLanguage.english)
                }

                Picker(L10n.t(.metricDisplayLabel, lang: lang), selection: $store.settings.metricDisplayMode) {
                    Text("\(L10n.t(.used, lang: lang)) (%)").tag(MetricDisplayMode.used)
                    Text("\(L10n.t(.remaining, lang: lang)) (%)").tag(MetricDisplayMode.remaining)
                }
                .pickerStyle(.segmented)

                Picker(L10n.t(.refreshIntervalLabel, lang: lang), selection: $store.settings.refreshIntervalMinutes) {
                    Text("1 min").tag(1)
                    Text("3 min").tag(3)
                    Text("5 min").tag(5)
                    Text("10 min").tag(10)
                    Text("15 min").tag(15)
                }
            }

            Section {
                Toggle(L10n.t(.launchAtLoginLabel, lang: lang), isOn: $store.settings.launchAtLogin)

                Toggle(isOn: $store.settings.privacyMode) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t(.privacyMode, lang: lang))
                        Text(L10n.t(.privacyModeDesc, lang: lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: $store.settings.demoModeEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t(.demoMode, lang: lang))
                        Text(L10n.t(.demoModeDesc, lang: lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 2. Accounts Tab

private struct AccountsSettingsTab: View {
    let store: AppStore

    @State private var showingAddSheet = false
    @State private var editingAccount: AccountConfig?

    var body: some View {
        let lang = store.settings.language
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    store.scanAndAddLocalAccounts()
                } label: {
                    Label(L10n.t(.scanLocalAccounts, lang: lang), systemImage: "magnifyingglass")
                }

                Spacer()

                if let msg = store.lastDiscoveryMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    showingAddSheet = true
                } label: {
                    Label(L10n.t(.addAccount, lang: lang), systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()

            Divider()

            if store.accounts.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "person.2.slash")
                        .font(.system(size: 32))
                        .foregroundStyle(.secondary)
                    Text(L10n.t(.noAccountsTitle, lang: lang))
                        .font(.headline)
                    Text(L10n.t(.noAccountsSubtitle, lang: lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(store.accounts.sorted(by: { $0.sortOrder < $1.sortOrder })) { account in
                        AccountSettingsRow(
                            account: account,
                            snapshot: store.snapshot(for: account.id),
                            lang: lang,
                            onTogglePin: { store.togglePin(id: account.id) },
                            onMoveUp: { store.moveAccount(id: account.id, direction: -1) },
                            onMoveDown: { store.moveAccount(id: account.id, direction: 1) },
                            onEdit: { editingAccount = account }
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddSheet) {
            AccountEditorSheet(store: store, existingAccount: nil) {
                showingAddSheet = false
            }
        }
        .sheet(item: $editingAccount) { acc in
            AccountEditorSheet(store: store, existingAccount: acc) {
                editingAccount = nil
            }
        }
    }
}

private struct AccountSettingsRow: View {
    let account: AccountConfig
    let snapshot: UsageSnapshot?
    let lang: AppLanguage
    let onTogglePin: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ProviderBadgeView(provider: account.provider, accent: account.accentColor, size: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(account.customName)
                        .font(.system(size: 13, weight: .semibold))
                    Text("[\(account.effectiveShortLabel)]")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(snapshot?.effectivePlanLabel(override: account.planOverride) ?? (account.planOverride?.displayName ?? L10n.t(.planAutoDetect, lang: lang)))
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(account.accentColor.swiftUIColor.opacity(0.15))
                        .foregroundStyle(account.accentColor.swiftUIColor)
                        .clipShape(Capsule())
                }
                Text("\(account.provider.displayName) · \(account.auth.kind.rawValue)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: onTogglePin) {
                Image(systemName: account.pinnedToMenuBar ? "pin.fill" : "pin.slash")
                    .foregroundStyle(account.pinnedToMenuBar ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .help(L10n.t(.pinnedToMenuBarLabel, lang: lang))

            Button(action: onMoveUp) {
                Image(systemName: "chevron.up")
            }
            .buttonStyle(.borderless)

            Button(action: onMoveDown) {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(.borderless)

            Button(L10n.t(.editAccount, lang: lang), action: onEdit)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.vertical, 3)
    }
}

// MARK: - 3. Templates Tab (Live Menu Bar Preview + Custom Format + Popover Layout)

private struct TemplatesSettingsTab: View {
    @Bindable var store: AppStore
    @State private var previewDarkMenuBar = true
    @State private var previewUseSampleData = false

    var body: some View {
        let lang = store.settings.language
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Live Menu Bar Preview
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t(.livePreviewLabel, lang: lang))
                            .font(.headline)
                        Spacer()
                        Picker("", selection: $previewDarkMenuBar) {
                            Text("Dark").tag(true)
                            Text("Light").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 120)
                    }

                    MenuBarLivePreviewStrip(store: store, isDark: previewDarkMenuBar)

                    Toggle(isOn: $store.settings.showWeeklyInMenuBar) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L10n.t(.showWeeklyInMenuBarLabel, lang: lang))
                                .font(.system(size: 12, weight: .medium))
                            Text(L10n.t(.showWeeklyInMenuBarDesc, lang: lang))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .disabled(store.settings.menuBarTemplate == .custom)
                    .padding(.top, 4)
                }

                // Menu Bar Exposure Mode (Combined vs Split)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            let selected = store.settings.menuBarDisplayMode == mode
                            Button {
                                store.settings.menuBarDisplayMode = mode
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(L10n.t(mode == .combined ? .modeCombined : .modeSplit, lang: lang))
                                            .font(.system(size: 12.5, weight: .semibold))
                                        Spacer()
                                        if selected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color.accentColor)
                                        }
                                    }
                                    Text(L10n.t(mode == .combined ? .modeCombinedDesc : .modeSplitDesc, lang: lang))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04))
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Menu Bar Templates Grid (6 presets + Custom)
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.t(.tabTemplates, lang: lang) + " — Menu Bar")
                        .font(.headline)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(MenuBarTemplate.allCases) { tpl in
                            let selected = store.settings.menuBarTemplate == tpl
                            Button {
                                store.settings.menuBarTemplate = tpl
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(L10n.t(tpl.titleKey, lang: lang))
                                            .font(.system(size: 12, weight: .semibold))
                                        Spacer()
                                        if selected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color.accentColor)
                                        }
                                    }
                                    Text(L10n.t(tpl.descKey, lang: lang))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04))
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Custom Format Pattern Editor
                if store.settings.menuBarTemplate == .custom {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.t(.customFormatLabel, lang: lang))
                            .font(.subheadline.bold())
                        TextField("{dot} {short} {5h}% ({reset})", text: $store.settings.customMenuBarFormat)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                        Text(L10n.t(.customFormatTokensHint, lang: lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        // Quick token insert chips
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 6)], spacing: 6) {
                            ForEach(TemplateFormatter.availableTokens, id: \.token) { item in
                                Button {
                                    if store.settings.customMenuBarFormat.isEmpty {
                                        store.settings.customMenuBarFormat = item.token
                                    } else {
                                        store.settings.customMenuBarFormat += " \(item.token)"
                                    }
                                } label: {
                                    Text(item.token)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .frame(maxWidth: .infinity)
                                        .background(Color.primary.opacity(0.07))
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                }
                                .buttonStyle(.plain)
                                .help(lang.resolvedIsKorean ? item.ko : item.en)
                            }
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.04)))
                }

                // Popover Dashboard Layout Templates + Live Preview
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.t(.tabTemplates, lang: lang) + " — Popover Dashboard")
                        .font(.headline)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(PopoverTemplate.allCases) { tpl in
                            let selected = store.settings.popoverTemplate == tpl
                            Button {
                                store.settings.popoverTemplate = tpl
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(L10n.t(tpl.titleKey, lang: lang))
                                            .font(.system(size: 12, weight: .semibold))
                                        Spacer()
                                        if selected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color.accentColor)
                                        }
                                    }
                                    Text(L10n.t(tpl.descKey, lang: lang))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04))
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Live Popover Dashboard Preview
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.t(.popoverLivePreviewLabel, lang: lang))
                                .font(.subheadline.bold())
                            Spacer()
                            Picker("", selection: $previewUseSampleData) {
                                Text(L10n.t(.previewMyAccounts, lang: lang)).tag(false)
                                Text(L10n.t(.previewSampleData, lang: lang)).tag(true)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 170)
                        }

                        PopoverDashboardLivePreviewBox(
                            store: store,
                            useSampleData: previewUseSampleData,
                            isDark: previewDarkMenuBar
                        )
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
        }
    }
}

private struct MenuBarLivePreviewStrip: View {
    let store: AppStore
    let isDark: Bool

    var body: some View {
        let previewAccounts: [MenuBarAccountItem] = {
            let pinned = store.pinnedAccountsForMenuBar
            if !pinned.isEmpty {
                return pinned.map { MenuBarAccountItem(account: $0, snapshot: store.snapshot(for: $0.id)) }
            }
            return DemoSnapshotFactory.sampleAccounts().prefix(3).map {
                MenuBarAccountItem(account: $0, snapshot: DemoSnapshotFactory.snapshot(for: $0))
            }
        }()

        let rendered = MenuBarImageRenderer.renderStrip(
            items: previewAccounts,
            settings: store.settings,
            isDarkMenuBar: isDark
        )

        HStack {
            Spacer()
            Image(nsImage: rendered)
                .interpolation(.high)
            Spacer()
        }
        .frame(height: 34)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isDark ? Color(white: 0.14) : Color(white: 0.92))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15), lineWidth: 1))
        )
    }
}

private struct PopoverDashboardLivePreviewBox: View {
    let store: AppStore
    let useSampleData: Bool
    let isDark: Bool

    var body: some View {
        let showSample = useSampleData || store.displayAccounts.isEmpty
        let previewAccounts: [AccountConfig] = showSample
            ? DemoSnapshotFactory.sampleAccounts()
            : store.displayAccounts

        let previewSnapshots: [UUID: UsageSnapshot] = {
            if !showSample { return store.snapshots }
            var map: [UUID: UsageSnapshot] = [:]
            for acc in previewAccounts {
                map[acc.id] = DemoSnapshotFactory.snapshot(for: acc)
            }
            return map
        }()

        let previewHistory: [UUID: [UsageHistoryPoint]] = {
            if !showSample { return store.history }
            var map: [UUID: [UsageHistoryPoint]] = [:]
            for acc in previewAccounts {
                if let used = previewSnapshots[acc.id]?.primaryWindow?.usedPercent {
                    map[acc.id] = DemoSnapshotFactory.sampleHistory(base: used)
                }
            }
            return map
        }()

        let previewWidth: CGFloat = switch store.settings.popoverTemplate {
        case .cardGrid: 420
        case .detailed: 400
        case .compactList: 360
        case .minimal: 320
        }

        HStack {
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                // Simulated mini popover header
                HStack(spacing: 6) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    Text("Cadence")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                    Spacer()
                    Text(L10n.t(store.settings.popoverTemplate.titleKey, lang: store.settings.language))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Divider()

                PopoverDashboardContentBody(
                    template: store.settings.popoverTemplate,
                    accounts: previewAccounts,
                    snapshots: previewSnapshots,
                    history: previewHistory,
                    settings: store.settings,
                    focusedAccountId: nil
                )
                .padding(12)
            }
            .frame(width: previewWidth)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isDark ? Color(white: 0.13) : Color(white: 0.97))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(isDark ? 0.45 : 0.14), radius: 10, y: 4)
            )
            .environment(\.colorScheme, isDark ? .dark : .light)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isDark ? Color(white: 0.08) : Color(white: 0.89))
        )
    }
}

// MARK: - 4. Notifications Tab

private struct NotificationsSettingsTab: View {
    @Bindable var store: AppStore

    var body: some View {
        let lang = store.settings.language
        Form {
            Section {
                Toggle(L10n.t(.notificationsEnableLabel, lang: lang), isOn: $store.settings.notificationsEnabled)

                VStack(alignment: .leading) {
                    HStack {
                        Text(L10n.t(.warningThresholdLabel, lang: lang))
                        Spacer()
                        Text("\(store.settings.warningThresholdPercent)%")
                            .monospacedDigit()
                            .foregroundStyle(.orange)
                    }
                    Slider(value: $store.warningThresholdDouble, in: 50...90, step: 5)
                        .disabled(!store.settings.notificationsEnabled)
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text(L10n.t(.criticalThresholdLabel, lang: lang))
                        Spacer()
                        Text("\(store.settings.criticalThresholdPercent)%")
                            .monospacedDigit()
                            .foregroundStyle(.red)
                    }
                    Slider(value: $store.criticalThresholdDouble, in: 70...99, step: 1)
                        .disabled(!store.settings.notificationsEnabled)
                }

                Toggle(L10n.t(.notifyOnResetLabel, lang: lang), isOn: $store.settings.notifyOnReset)
                    .disabled(!store.settings.notificationsEnabled)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 5. Updates Tab (Sparkle 2)

private struct UpdatesSettingsTab: View {
    @Bindable var store: AppStore
    let updater: AppUpdater

    var body: some View {
        let lang = store.settings.language
        Form {
            Section {
                HStack {
                    Text(L10n.t(.currentVersionLabel, lang: lang))
                    Spacer()
                    Text(updater.currentVersionString)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Image(systemName: updater.isConfigured ? "checkmark.seal.fill" : "info.circle")
                        .foregroundStyle(updater.isConfigured ? .green : .orange)
                    Text(updater.isConfigured ? L10n.t(.updaterStatusReady, lang: lang) : L10n.t(.updaterStatusUnconfigured, lang: lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle(L10n.t(.autoCheckUpdatesLabel, lang: lang), isOn: $store.settings.autoCheckUpdates)
                Toggle(L10n.t(.autoDownloadUpdatesLabel, lang: lang), isOn: $store.settings.autoDownloadUpdates)
                    .disabled(!store.settings.autoCheckUpdates)

                Picker(L10n.t(.updateChannelLabel, lang: lang), selection: $store.settings.updateChannel) {
                    Text(L10n.t(.channelStable, lang: lang)).tag(UpdateChannel.stable)
                    Text(L10n.t(.channelBeta, lang: lang)).tag(UpdateChannel.beta)
                }
            }

            Section {
                HStack {
                    Button {
                        updater.checkForUpdates()
                    } label: {
                        Text(updater.updateReadyToInstall ? L10n.t(.updateReadyRestart, lang: lang) : L10n.t(.checkForUpdates, lang: lang))
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!updater.canCheckForUpdates && !updater.updateReadyToInstall)
                }
            }
        }
        .formStyle(.grouped)
    }
}
