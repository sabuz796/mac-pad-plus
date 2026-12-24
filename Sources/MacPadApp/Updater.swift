import Foundation
import MacPadCore
import Sparkle

/// Sparkle behind the Updates settings. Sparkle keeps these choices in the
/// app's defaults itself, so they are not in settings.json.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    private let prompt = UpdatePrompt()
    private let controller: SPUStandardUpdaterController
    private var updater: SPUUpdater { controller.updater }

    /// Only the bundle that build.sh makes has the feed and the public key.
    /// `swift run` has neither, and Sparkle would show an error at start.
    let isAvailable = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil

    @Published var checksAutomatically: Bool {
        didSet { updater.automaticallyChecksForUpdates = checksAutomatically }
    }
    @Published var interval: UpdateInterval {
        didSet { updater.updateCheckInterval = interval.seconds }
    }
    @Published var installsAutomatically: Bool {
        didSet { updater.automaticallyDownloadsUpdates = installsAutomatically }
    }

    private init() {
        controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: prompt,
            userDriverDelegate: prompt
        )
        let updater = controller.updater
        checksAutomatically = updater.automaticallyChecksForUpdates
        interval = UpdateInterval(seconds: updater.updateCheckInterval)
        installsAutomatically = updater.automaticallyDownloadsUpdates
        prompt.showSparkleWindow = { [controller] in controller.checkForUpdates(nil) }
    }

    /// Sparkle's own update window can change these too, so Settings reads
    /// them again each time it opens.
    func refresh() {
        let updater = controller.updater
        if checksAutomatically != updater.automaticallyChecksForUpdates {
            checksAutomatically = updater.automaticallyChecksForUpdates
        }
        let current = UpdateInterval(seconds: updater.updateCheckInterval)
        if interval != current {
            interval = current
        }
        if installsAutomatically != updater.automaticallyDownloadsUpdates {
            installsAutomatically = updater.automaticallyDownloadsUpdates
        }
    }

    func start() {
        guard isAvailable else { return }
        // A feed address in the app's defaults beats Info.plist, and any app
        // running as this user can write it, so only Info.plist's counts.
        updater.clearFeedURLFromUserDefaults()
        controller.startUpdater()
    }

    func checkNow() {
        // With an update waiting, Sparkle ignores a new check.
        if !prompt.show() {
            controller.checkForUpdates(nil)
        }
    }
}
