import Foundation
import Observation
import ServiceManagement
import UserNotifications
import AIBarCore

@MainActor
@Observable
public final class AppStore {
    public var accounts: [AccountConfig] = [] {
        didSet {
            persistConfig()
            onMenuBarNeedsUpdate?()
        }
    }

    public var settings: AppSettings = AppSettings() {
        didSet {
            guard oldValue != settings else { return }
            persistConfig()
            if oldValue.launchAtLogin != settings.launchAtLogin {
                syncLaunchAtLogin()
            }
            if oldValue.refreshIntervalMinutes != settings.refreshIntervalMinutes {
                restartRefreshLoop()
            }
            if oldValue.demoModeEnabled != settings.demoModeEnabled {
                if settings.demoModeEnabled {
                    seedDemoSnapshots()
                }
            }
            onSettingsChanged?(settings)
            onMenuBarNeedsUpdate?()
        }
    }

    public var snapshots: [UUID: UsageSnapshot] = [:]
    public var history: [UUID: [UsageHistoryPoint]] = [:]
    public var isRefreshing: Bool = false
    public var lastRefreshDate: Date?
    public var focusedAccountId: UUID?
    public var lastDiscoveryMessage: String?

    @ObservationIgnored public var onMenuBarNeedsUpdate: (() -> Void)?
    @ObservationIgnored public var onSettingsChanged: ((AppSettings) -> Void)?

    @ObservationIgnored private let configStore: ConfigStore
    @ObservationIgnored private let keychain: KeychainStore
    @ObservationIgnored private let router: ProviderRouter
    @ObservationIgnored private var notificationEvaluator = QuotaNotificationEvaluator()
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var isBootstrapping = true

    public init(
        configStore: ConfigStore = ConfigStore(),
        keychain: KeychainStore = .shared,
        router: ProviderRouter = ProviderRouter()
    ) {
        self.configStore = configStore
        self.keychain = keychain
        self.router = router

        let loaded = configStore.loadConfig()
        self.settings = loaded.settings
        self.accounts = loaded.accounts.sorted(by: { $0.sortOrder < $1.sortOrder })

        let cache = configStore.loadCache()
        self.snapshots = cache.snapshots
        self.history = cache.history

        if accounts.isEmpty {
            let discovered = LocalAccountDiscovery.scan(keychain: keychain)
            if !discovered.isEmpty {
                for (idx, candidate) in discovered.enumerated() {
                    accounts.append(AccountConfig(
                        provider: candidate.provider,
                        customName: candidate.suggestedName,
                        shortLabel: candidate.shortLabel,
                        planOverride: candidate.planHint,
                        auth: candidate.auth,
                        pinnedToMenuBar: true,
                        sortOrder: idx
                    ))
                }
            } else {
                // Start in Demo Mode if no local CLI credentials exist yet so the user sees immediate value
                self.settings.demoModeEnabled = true
                seedDemoSnapshots()
            }
        } else if settings.demoModeEnabled {
            seedDemoSnapshots()
        }

        isBootstrapping = false
        persistConfig()
    }

    // MARK: - Active Accounts (Real vs Demo)

    public var displayAccounts: [AccountConfig] {
        if settings.demoModeEnabled {
            return DemoSnapshotFactory.sampleAccounts()
        }
        return accounts.filter(\.isEnabled).sorted(by: { $0.sortOrder < $1.sortOrder })
    }

    public var pinnedAccountsForMenuBar: [AccountConfig] {
        displayAccounts.filter(\.pinnedToMenuBar)
    }

    public var warningThresholdDouble: Double {
        get { Double(settings.warningThresholdPercent) }
        set { settings.warningThresholdPercent = Int(newValue.rounded()) }
    }

    public var criticalThresholdDouble: Double {
        get { Double(settings.criticalThresholdPercent) }
        set { settings.criticalThresholdPercent = Int(newValue.rounded()) }
    }

    public func snapshot(for accountId: UUID) -> UsageSnapshot? {
        snapshots[accountId]
    }

    public func historyPoints(for accountId: UUID) -> [UsageHistoryPoint] {
        history[accountId] ?? []
    }

    public func hasSavedSecret(for accountId: UUID) -> Bool {
        keychain.readSecret(for: accountId) != nil
    }

    // MARK: - Lifecycle & Refresh Loop

    public func start() {
        requestNotificationPermissionIfBundled()
        restartRefreshLoop()
        Task {
            await refreshAll(force: true)
        }
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func restartRefreshLoop() {
        refreshTask?.cancel()
        let minutes = max(1, settings.refreshIntervalMinutes)
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(minutes * 60))
                guard !Task.isCancelled else { break }
                await self?.refreshAll(force: false)
            }
        }
    }

    public func refreshAll(force: Bool) async {
        guard !isRefreshing else { return }
        if settings.demoModeEnabled {
            seedDemoSnapshots()
            lastRefreshDate = Date()
            onMenuBarNeedsUpdate?()
            return
        }

        let targetAccounts = accounts.filter(\.isEnabled)
        guard !targetAccounts.isEmpty else {
            onMenuBarNeedsUpdate?()
            return
        }

        isRefreshing = true
        defer {
            isRefreshing = false
            lastRefreshDate = Date()
            persistCache()
            onMenuBarNeedsUpdate?()
        }

        let routerRef = self.router
        let keychainRef = self.keychain

        await withTaskGroup(of: (AccountConfig, Result<UsageSnapshot, Error>).self) { group in
            for account in targetAccounts {
                let secret = keychainRef.readSecret(for: account.id)
                group.addTask {
                    do {
                        let snap = try await routerRef.fetchUsage(for: account, secret: secret)
                        return (account, .success(snap))
                    } catch {
                        return (account, .failure(error))
                    }
                }
            }

            for await (account, result) in group {
                let previous = snapshots[account.id]
                switch result {
                case .success(let snap):
                    snapshots[account.id] = snap
                    appendHistory(for: account.id, snapshot: snap)
                    let events = notificationEvaluator.evaluate(
                        account: account,
                        previous: previous,
                        current: snap,
                        settings: settings
                    )
                    deliverNotifications(events)

                case .failure(let error):
                    let providerErr = error as? ProviderError
                    let health: AccountHealthState = (providerErr?.isAuthFailure == true) ? .authRequired : (previous != nil ? .stale : .error)
                    if var retained = previous {
                        retained.health = health
                        retained.errorMessage = error.localizedDescription
                        snapshots[account.id] = retained
                    } else {
                        snapshots[account.id] = UsageSnapshot(
                            accountId: account.id,
                            provider: account.provider,
                            sourceDescription: account.auth.kind.rawValue,
                            fetchedAt: Date(),
                            health: health,
                            errorMessage: error.localizedDescription
                        )
                    }
                }
            }
        }
    }

    // MARK: - Account CRUD

    public func upsertAccount(_ account: AccountConfig, newSecret: String?) {
        var normalized = account
        if let idx = accounts.firstIndex(where: { $0.id == account.id }) {
            accounts[idx] = normalized
        } else {
            normalized.sortOrder = (accounts.map(\.sortOrder).max() ?? -1) + 1
            accounts.append(normalized)
        }

        if let secret = newSecret?.trimmingCharacters(in: .whitespacesAndNewlines), !secret.isEmpty {
            try? keychain.saveSecret(secret, for: normalized.id)
        }

        if settings.demoModeEnabled {
            settings.demoModeEnabled = false
        }

        Task {
            await refreshSingle(account: normalized)
        }
    }

    public func deleteAccount(id: UUID) {
        accounts.removeAll(where: { $0.id == id })
        snapshots.removeValue(forKey: id)
        history.removeValue(forKey: id)
        keychain.deleteSecret(for: id)
        reindexSortOrder()
        persistCache()
    }

    public func moveAccount(id: UUID, direction: Int) {
        var ordered = accounts.sorted(by: { $0.sortOrder < $1.sortOrder })
        guard let idx = ordered.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0, target < ordered.count else { return }
        ordered.swapAt(idx, target)
        for i in ordered.indices {
            ordered[i].sortOrder = i
        }
        accounts = ordered
    }

    public func togglePin(id: UUID) {
        guard let idx = accounts.firstIndex(where: { $0.id == id }) else { return }
        accounts[idx].pinnedToMenuBar.toggle()
    }

    public func scanAndAddLocalAccounts() {
        let candidates = LocalAccountDiscovery.scan(keychain: keychain)
        var added = 0
        for candidate in candidates {
            let duplicate = accounts.contains { existing in
                existing.provider == candidate.provider
                    && existing.auth.kind == candidate.auth.kind
                    && existing.auth.profilePath == candidate.auth.profilePath
            }
            if !duplicate {
                let order = (accounts.map(\.sortOrder).max() ?? -1) + 1
                accounts.append(AccountConfig(
                    provider: candidate.provider,
                    customName: candidate.suggestedName,
                    shortLabel: candidate.shortLabel,
                    planOverride: candidate.planHint,
                    auth: candidate.auth,
                    pinnedToMenuBar: true,
                    sortOrder: order
                ))
                added += 1
            }
        }
        let isKo = settings.language.resolvedIsKorean
        if added > 0 {
            settings.demoModeEnabled = false
            lastDiscoveryMessage = isKo ? "\(added)개의 로컬 계정을 추가했습니다." : "Added \(added) local account(s)."
            Task { await refreshAll(force: true) }
        } else if candidates.isEmpty {
            lastDiscoveryMessage = isKo ? "감지된 로컬 CLI 계정이 없습니다." : "No local CLI credentials found."
        } else {
            lastDiscoveryMessage = isKo ? "모든 로컬 계정이 이미 등록되어 있습니다." : "All detected local accounts are already added."
        }
    }

    private func refreshSingle(account: AccountConfig) async {
        let secret = keychain.readSecret(for: account.id)
        do {
            let snap = try await router.fetchUsage(for: account, secret: secret)
            snapshots[account.id] = snap
            appendHistory(for: account.id, snapshot: snap)
        } catch {
            snapshots[account.id] = UsageSnapshot(
                accountId: account.id,
                provider: account.provider,
                fetchedAt: Date(),
                health: (error as? ProviderError)?.isAuthFailure == true ? .authRequired : .error,
                errorMessage: error.localizedDescription
            )
        }
        persistCache()
        onMenuBarNeedsUpdate?()
    }

    private func seedDemoSnapshots() {
        let samples = DemoSnapshotFactory.sampleAccounts()
        for acc in samples {
            let snap = DemoSnapshotFactory.snapshot(for: acc)
            snapshots[acc.id] = snap
            if let primary = snap.primaryWindow {
                history[acc.id] = DemoSnapshotFactory.sampleHistory(base: primary.usedPercent)
            }
        }
    }

    private func appendHistory(for accountId: UUID, snapshot: UsageSnapshot) {
        guard let primary = snapshot.primaryWindow else { return }
        var list = history[accountId] ?? []
        let point = UsageHistoryPoint(
            timestamp: snapshot.fetchedAt,
            primaryUsedPercent: primary.usedPercent,
            secondaryUsedPercent: snapshot.secondaryWindow?.usedPercent
        )
        list.append(point)
        if list.count > 48 {
            list.removeFirst(list.count - 48)
        }
        history[accountId] = list
    }

    private func reindexSortOrder() {
        for i in accounts.indices {
            accounts[i].sortOrder = i
        }
    }

    private func persistConfig() {
        guard !isBootstrapping else { return }
        configStore.saveConfig(PersistedAppConfig(accounts: accounts, settings: settings))
    }

    private func persistCache() {
        guard !settings.demoModeEnabled else { return }
        let realIds = Set(accounts.map(\.id))
        let filteredSnapshots = snapshots.filter { realIds.contains($0.key) }
        let filteredHistory = history.filter { realIds.contains($0.key) }
        configStore.saveCache(CachedUsageArchive(snapshots: filteredSnapshots, history: filteredHistory))
    }

    // MARK: - Notifications & Launch at Login

    private var isRunningInAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    private func requestNotificationPermissionIfBundled() {
        guard isRunningInAppBundle else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func deliverNotifications(_ events: [QuotaAlertEvent]) {
        guard isRunningInAppBundle, !events.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        for event in events {
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = event.body
            content.sound = event.isCritical ? .defaultCritical : .default
            let request = UNNotificationRequest(identifier: event.id, content: content, trigger: nil)
            center.add(request)
        }
    }

    private func syncLaunchAtLogin() {
        guard isRunningInAppBundle else { return }
        do {
            if settings.launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Silently ignore when unsigned / outside /Applications
        }
    }
}
