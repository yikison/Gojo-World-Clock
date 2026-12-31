import AppKit
import Sparkle

@MainActor final class AppUpdater: NSObject {
    static let shared = AppUpdater()
    private let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
    private var started = false
    var automatic: Bool {
        get { controller.updater.automaticallyChecksForUpdates && controller.updater.automaticallyDownloadsUpdates }
        set {
            UserDefaults.standard.set(!newValue, forKey: "disableUpdateCheck")
            controller.updater.automaticallyDownloadsUpdates = newValue
            controller.updater.automaticallyChecksForUpdates = newValue
        }
    }
    func start() {
        guard !started else { return }
        started = true
        if UserDefaults.standard.bool(forKey: "disableUpdateCheck") { automatic = false }
        controller.startUpdater()
    }
    func check() {
        start()
        controller.checkForUpdates(nil)
    }
}
