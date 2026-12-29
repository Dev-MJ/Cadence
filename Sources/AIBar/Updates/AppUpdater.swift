import Foundation
import Observation
import Sparkle
import AIBarCore

@MainActor
@Observable
public final class AppUpdater: NSObject, SPUUpdaterDelegate {
    public private(set) var isConfigured: Bool = false
    public private(set) var canCheckForUpdates: Bool = false
    public private(set) var updateReadyToInstall: Bool = false
    public private(set) var feedURLString: String = ""
    public private(set) var currentVersionString: String = "0.0.1"

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var channel: UpdateChannel = .stable
    @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?
    @ObservationIgnored public var onUpdateReadyChanged: (() -> Void)?

    public override init() {
        super.init()
        let info = Bundle.main.infoDictionary ?? [:]
        let shortVer = (info["CFBundleShortVersionString"] as? String) ?? "0.0.1"
        let buildVer = (info["CFBundleVersion"] as? String) ?? "1"
        self.currentVersionString = "\(shortVer) (\(buildVer))"

        let feed = (info["SUFeedURL"] as? String) ?? ""
        let pubKey = (info["SUPublicEDKey"] as? String) ?? ""
        self.feedURLString = feed

        let isAppBundle = Bundle.main.bundleURL.pathExtension == "app"
        let validFeed = !feed.isEmpty && !feed.contains("YOUR_GITHUB_USER") && URL(string: feed) != nil
        let validKey = !pubKey.isEmpty && !pubKey.contains("REPLACE_WITH_EDDSA")

        guard isAppBundle, validFeed, validKey else {
            self.isConfigured = false
            self.canCheckForUpdates = false
            return
        }

        let ctrl = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: self,
            userDriverDelegate: nil
        )
        self.controller = ctrl
        self.isConfigured = true
        self.canCheckForUpdates = ctrl.updater.canCheckForUpdates

        self.canCheckObservation = ctrl.updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] updater, _ in
            Task { @MainActor in
                self?.canCheckForUpdates = updater.canCheckForUpdates
            }
        }
    }

    public func applySettings(_ settings: AppSettings) {
        self.channel = settings.updateChannel
        guard let updater = controller?.updater else { return }
        updater.automaticallyChecksForUpdates = settings.autoCheckUpdates
        updater.automaticallyDownloadsUpdates = settings.autoCheckUpdates && settings.autoDownloadUpdates
    }

    public func checkForUpdates() {
        guard let controller else { return }
        controller.checkForUpdates(nil)
    }

    // MARK: - SPUUpdaterDelegate

    nonisolated public func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        MainActor.assumeIsolated {
            channel == .beta ? Set(["beta"]) : Set()
        }
    }

    /// CodexBar pattern: record that an update is staged & ready so UI shows
    /// "Update Ready · Restart Now", and return `false` so Sparkle retains
    /// installation control without stalling manual re-checks.
    nonisolated public func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        Task { @MainActor [weak self] in
            self?.updateReadyToInstall = true
            self?.onUpdateReadyChanged?()
        }
        return false
    }
}
