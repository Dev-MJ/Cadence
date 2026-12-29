import AppKit
import SwiftUI
import AIBarCore

@main
struct AIBarMain {
    @MainActor private static var strongDelegate: AppDelegate?

    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        strongDelegate = delegate
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = AppStore()
    private let updater = AppUpdater()
    private var statusItemManager: StatusItemManager?
    private var settingsWindow: NSWindow?
    private var appearanceObservation: NSKeyValueObservation?

    func applicationDidFinishLaunching(_ notification: Notification) {
        updater.applySettings(store.settings)

        let manager = StatusItemManager(
            store: store,
            updater: updater,
            openSettingsAction: { [weak self] in
                self?.showSettingsWindow()
            }
        )
        self.statusItemManager = manager

        store.onMenuBarNeedsUpdate = { [weak manager] in
            manager?.rebuildStatusItems()
        }
        store.onSettingsChanged = { [weak self] newSettings in
            self?.updater.applySettings(newSettings)
        }
        updater.onUpdateReadyChanged = { [weak manager] in
            manager?.rebuildStatusItems()
        }

        // Redraw menu bar items if macOS switches Dark/Light appearance
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                self?.statusItemManager?.rebuildStatusItems()
            }
        }

        manager.rebuildStatusItems()
        store.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.stop()
    }

    func showSettingsWindow() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(rootView: SettingsWindowView(store: store, updater: updater))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Cadence Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
