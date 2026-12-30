import SwiftUI
import AIBarCore

final class SettingsTabController: NSTabViewController {
    private var language: AppLanguage?

    init(store: AppStore, updater: AppUpdater) {
        super.init(nibName: nil, bundle: nil)
        tabStyle = .toolbar
        addPane(.tabGeneral, "gearshape", GeneralSettingsTab(store: store, updater: updater))
        addPane(.tabAccounts, "person.2", AccountsSettingsTab(store: store))
        addPane(.tabTemplates, "paintbrush", TemplatesSettingsTab(store: store))
        addPane(.tabNotifications, "bell.badge", NotificationsSettingsTab(store: store))
        addPane(.tabUpdates, "arrow.triangle.2.circlepath", UpdatesSettingsTab(store: store, updater: updater))
        updateLanguage(store.settings.language)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func addPane<Content: View>(_ key: L10nKey, _ symbol: String, _ content: Content) {
        let host = NSHostingController(rootView: content.formStyle(.grouped).toggleStyle(.switch))
        let item = NSTabViewItem(viewController: host)
        item.identifier = key.rawValue
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        addTabViewItem(item)
    }

    func updateLanguage(_ newLanguage: AppLanguage) {
        guard language != newLanguage else { return }
        language = newLanguage
        title = "Cadence " + L10n.t(.settings, lang: newLanguage)
        for item in tabViewItems {
            guard let id = item.identifier as? String, let key = L10nKey(rawValue: id) else { continue }
            let label = L10n.t(key, lang: newLanguage)
            item.label = label
            item.viewController?.title = label
        }
    }
}

private struct AppVersionRow: View {
    let version: String
    let lang: AppLanguage

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t(.appTitle, lang: lang))
                    .font(.title2.bold())
                Text("\(L10n.t(.currentVersionLabel, lang: lang))  \(version)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 1. General Tab

private struct GeneralSettingsTab: View {
    @Bindable var store: AppStore
    let updater: AppUpdater

    var body: some View {
        let lang = store.settings.language
        Form {
            Section {
                AppVersionRow(version: updater.currentVersionString, lang: lang)
            }

            Section(L10n.t(.displaySettings, lang: lang)) {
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
                    ForEach([1, 3, 5, 10, 15], id: \.self) { minutes in
                        Text(lang.resolvedIsKorean ? "\(minutes)분" : "\(minutes) min").tag(minutes)
                    }
                }
            }

            Section(L10n.t(.behaviorSettings, lang: lang)) {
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
    }
}

// MARK: - 2. Accounts Tab

private struct AccountsSettingsTab: View {
    let store: AppStore

    @State private var showingAddSheet = false
    @State private var editingAccount: AccountConfig?

    var body: some View {
        let lang = store.settings.language
        Form {
            Section {
                HStack {
                    Button {
                        store.scanAndAddLocalAccounts()
                    } label: {
                        Label(L10n.t(.scanLocalAccounts, lang: lang), systemImage: "magnifyingglass")
                    }
                    Spacer()
                    Button {
                        showingAddSheet = true
                    } label: {
                        Label(L10n.t(.addAccount, lang: lang), systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
            } footer: {
                if let message = store.lastDiscoveryMessage {
                    Text(message)
                }
            }

            if store.accounts.isEmpty {
                ContentUnavailableView {
                    Label(L10n.t(.noAccountsTitle, lang: lang), systemImage: "person.2")
                } description: {
                    Text(L10n.t(.noAccountsSubtitle, lang: lang))
                }
                .padding(.vertical, 36)
                .listRowBackground(Color.clear)
            } else {
                Section(L10n.t(.tabAccounts, lang: lang)) {
                    let accounts = store.accounts.sorted { $0.sortOrder < $1.sortOrder }
                    ForEach(accounts) { account in
                        AccountSettingsRow(
                            account: account,
                            snapshot: store.snapshot(for: account.id),
                            lang: lang,
                            canMoveUp: account.id != accounts.first?.id,
                            canMoveDown: account.id != accounts.last?.id,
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
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onTogglePin: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onEdit: () -> Void

    private var authLabel: L10nKey {
        switch account.auth.kind {
        case .localAuto: .authLocalAuto
        case .customProfilePath: .authCustomProfile
        case .oauthToken: .authOAuthToken
        case .sessionCookie: .authSessionCookie
        case .adminOrAPIKey: .authAPIKey
        case .demo: .demoMode
        }
    }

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
                Text("\(account.provider.displayName) · \(L10n.t(authLabel, lang: lang))")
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
            .disabled(!canMoveUp)
            .help(L10n.t(.moveUp, lang: lang))

            Button(action: onMoveDown) {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(.borderless)
            .disabled(!canMoveDown)
            .help(L10n.t(.moveDown, lang: lang))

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
        Form {
            Section {
                Picker(L10n.t(.livePreviewLabel, lang: lang), selection: $previewDarkMenuBar) {
                    Text(L10n.t(.previewDark, lang: lang)).tag(true)
                    Text(L10n.t(.previewLight, lang: lang)).tag(false)
                }
                .pickerStyle(.segmented)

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
                .disabled(store.settings.menuBarTemplate == .custom)
            }

            Section(L10n.t(.menuBarLayout, lang: lang)) {
                VStack(alignment: .leading, spacing: 6) {
                    Picker(L10n.t(.menuBarLayout, lang: lang), selection: $store.settings.menuBarDisplayMode) {
                        Text(L10n.t(.modeCombined, lang: lang)).tag(MenuBarDisplayMode.combined)
                        Text(L10n.t(.modeSplit, lang: lang)).tag(MenuBarDisplayMode.split)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    Text(L10n.t(store.settings.menuBarDisplayMode == .combined ? .modeCombinedDesc : .modeSplitDesc, lang: lang))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                TemplateGrid(selection: $store.settings.menuBarTemplate, lang: lang)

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
                }
            }

            Section(L10n.t(.dashboardLayout, lang: lang)) {
                TemplateGrid(selection: $store.settings.popoverTemplate, lang: lang)
                Picker(L10n.t(.popoverLivePreviewLabel, lang: lang), selection: $previewUseSampleData) {
                    Text(L10n.t(.previewMyAccounts, lang: lang)).tag(false)
                    Text(L10n.t(.previewSampleData, lang: lang)).tag(true)
                }
                .pickerStyle(.segmented)

                PopoverDashboardLivePreviewBox(
                    store: store,
                    useSampleData: previewUseSampleData,
                    isDark: previewDarkMenuBar
                )
            }
        }
    }
}

private protocol SettingsTemplate: Identifiable, CaseIterable, Equatable {
    var titleKey: L10nKey { get }
    var descKey: L10nKey { get }
}

extension MenuBarTemplate: SettingsTemplate {}
extension PopoverTemplate: SettingsTemplate {}

private struct TemplateGrid<Template: SettingsTemplate>: View {
    @Binding var selection: Template
    let lang: AppLanguage

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(Array(Template.allCases)) { template in
                let selected = selection == template
                Button {
                    selection = template
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? Color.accentColor : .secondary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.t(template.titleKey, lang: lang))
                                .font(.headline)
                            Text(L10n.t(template.descKey, lang: lang))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .padding(10)
                    .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
                    .background(selected ? Color.accentColor.opacity(0.09) : Color.clear, in: .rect(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(selected ? Color.accentColor : Color(nsColor: .separatorColor))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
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

                Toggle(L10n.t(.notifyOnResetLabel, lang: lang), isOn: $store.settings.notifyOnReset)
                    .disabled(!store.settings.notificationsEnabled)
            }

            Section(L10n.t(.usageThresholds, lang: lang)) {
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
            }
        }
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
                    AppVersionRow(version: updater.currentVersionString, lang: lang)
                    Button {
                        updater.checkForUpdates()
                    } label: {
                        Text(L10n.t(updater.updateReadyToInstall ? .updateReadyRestart : .checkForUpdates, lang: lang))
                    }
                    .disabled(!updater.canCheckForUpdates && !updater.updateReadyToInstall)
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
        }
    }
}
