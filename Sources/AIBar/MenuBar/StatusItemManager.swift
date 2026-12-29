import AppKit
import SwiftUI
import AIBarCore

@MainActor
final class StatusItemManager: NSObject, NSPopoverDelegate {
    private let store: AppStore
    private let updater: AppUpdater
    private let openSettingsAction: () -> Void

    private var statusItem: NSStatusItem?
    private var segmentBounds: [(accountId: UUID, minX: CGFloat, maxX: CGFloat)] = []
    private let popover = NSPopover()
    private var eventMonitor: Any?

    init(store: AppStore, updater: AppUpdater, openSettingsAction: @escaping () -> Void) {
        self.store = store
        self.updater = updater
        self.openSettingsAction = openSettingsAction
        super.init()

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = NSHostingController(
            rootView: PopoverDashboardRootView(
                store: store,
                updater: updater,
                openSettings: { [weak self] in
                    self?.closePopover()
                    self?.openSettingsAction()
                }
            )
        )
    }

    func rebuildStatusItems() {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.autosaveName = "com.devmj.cadence.mainStatusItem"
            if let button = item.button {
                button.target = self
                button.action = #selector(handleStatusItemClick(_:))
                button.sendAction(on: [.leftMouseUp, .rightMouseUp])
                button.imagePosition = .imageOnly
            }
            statusItem = item
        }

        guard let statusItem else { return }
        let isDark = isMenuBarDark()
        let pinned = store.pinnedAccountsForMenuBar
        let items = pinned.map { account in
            MenuBarAccountItem(account: account, snapshot: store.snapshot(for: account.id))
        }

        let rendered = MenuBarImageRenderer.renderForMenuBar(
            items: items,
            settings: store.settings,
            isDarkMenuBar: isDark
        )
        segmentBounds = rendered.segmentBounds
        statusItem.button?.image = rendered.image
        statusItem.length = rendered.image.size.width + 6

        if pinned.isEmpty {
            statusItem.button?.toolTip = "Cadence"
        } else {
            let names = pinned.map { $0.displayName(privacyMode: store.settings.privacyMode) }.joined(separator: " · ")
            statusItem.button?.toolTip = "Cadence — \(names)"
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(relativeTo: sender, focusedAccountId: nil)
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu(from: sender)
            return
        }

        // Hit-test which account segment was clicked in Split mode
        let localPoint = sender.convert(event.locationInWindow, from: nil)
        let focusedId = segmentBounds.first(where: { localPoint.x >= $0.minX && localPoint.x <= $0.maxX + 6 })?.accountId
        togglePopover(relativeTo: sender, focusedAccountId: focusedId)
    }

    private func togglePopover(relativeTo button: NSStatusBarButton, focusedAccountId: UUID?) {
        if popover.isShown {
            closePopover()
            return
        }
        store.focusedAccountId = focusedAccountId
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.closePopover()
            }
        }
    }

    func closePopover() {
        popover.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func showContextMenu(from button: NSStatusBarButton) {
        let lang = store.settings.language
        let menu = NSMenu()

        let refreshItem = NSMenuItem(title: L10n.t(.refreshNow, lang: lang), action: #selector(menuRefresh), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let modeTitle = store.settings.menuBarDisplayMode == .combined
            ? L10n.t(.modeSplit, lang: lang)
            : L10n.t(.modeCombined, lang: lang)
        let toggleMode = NSMenuItem(title: modeTitle, action: #selector(menuToggleMode), keyEquivalent: "")
        toggleMode.target = self
        menu.addItem(toggleMode)

        menu.addItem(.separator())

        let updateTitle = updater.updateReadyToInstall
            ? L10n.t(.updateReadyRestart, lang: lang)
            : L10n.t(.checkForUpdates, lang: lang)
        let updateItem = NSMenuItem(title: updateTitle, action: #selector(menuCheckUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        let settingsItem = NSMenuItem(title: L10n.t(.settings, lang: lang), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.t(.quit, lang: lang), action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        if let statusItem {
            statusItem.menu = menu
            button.performClick(nil)
            statusItem.menu = nil
        }
    }

    @objc private func menuRefresh() {
        Task { await store.refreshAll(force: true) }
    }

    @objc private func menuToggleMode() {
        store.settings.menuBarDisplayMode = store.settings.menuBarDisplayMode == .combined ? .split : .combined
    }

    @objc private func menuCheckUpdates() {
        updater.checkForUpdates()
    }

    @objc private func menuOpenSettings() {
        openSettingsAction()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func isMenuBarDark() -> Bool {
        let appearance = statusItem?.button?.effectiveAppearance ?? NSApp.effectiveAppearance
        let match = appearance.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua
    }
}
