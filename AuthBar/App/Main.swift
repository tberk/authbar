import AppKit

@main
@MainActor
enum Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    #if DEBUG
    private let model = ScreenshotMode.outputDirectory == nil ? AppModel() : AppModel(settings: ScreenshotMode.settings())
    #else
    private let model = AppModel()
    #endif
    private var statusController: StatusItemController?
    private var windows: WindowCoordinator?
    private var lockObserver: SystemLockObserver?

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if let output = ScreenshotMode.outputDirectory {
            Task { await ScreenshotMode.run(model: model, output: output) }
            return
        }
        #endif
        let windows = WindowCoordinator(model: model)
        self.windows = windows
        statusController = StatusItemController(model: model, windows: windows)
        lockObserver = SystemLockObserver { [weak model] event in model?.systemDidLock(event) }
        model.onLock = { [weak windows] in windows?.closeSensitiveWindows() }
        model.settings.onThemeChange = { [weak windows] in windows?.themeDidChange() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.clipboard.clearIfStillOurs()
        model.lock()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
