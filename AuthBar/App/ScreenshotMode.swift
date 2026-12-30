#if DEBUG
import AppKit
import AuthBarCore
import SwiftUI

/// Debug builds only. Renders the real views with demo accounts and writes PNGs
/// for the README, then quits. Nothing touches the Keychain.
///
///     AuthBar.app/Contents/MacOS/AuthBar -screenshots <output-directory>
///
/// Add `-screenshotThemes matrix,amber` to render only some of the themes, and
/// `-layout list` or `-density compact` for the other ways to list the accounts.
///
/// Run it through `scripts/screenshots.sh`, which builds an unsandboxed copy
/// so the files can land in the repository.
@MainActor
enum ScreenshotMode {
    nonisolated static var outputDirectory: URL? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-screenshots"), args.indices.contains(index + 1) else { return nil }
        return URL(fileURLWithPath: args[index + 1], isDirectory: true)
    }

    private static let scale: CGFloat = 2
    private static let settingsSuite = "authbar.screenshots.\(ProcessInfo.processInfo.processIdentifier)"

    /// Default settings of its own, so the images don't depend on the user's.
    static func settings() -> AppSettings { AppSettings(defaults: UserDefaults(suiteName: settingsSuite)!) }

    /// Every theme, or those named by `-screenshotThemes`. System would only repeat Light or Dark.
    private static var themes: [AppTheme] {
        let names = UserDefaults.standard.string(forKey: "screenshotThemes")?.split(separator: ",").map(String.init)
        return AppTheme.allCases.filter { $0 != .system && names?.contains($0.rawValue) != false }
    }

    static func run(model: AppModel, output: URL) async {
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let demo = demoAccounts()
        let hovered = demo.first { $0.0.issuer == "GitHub" }?.0.id
        let noAction = PanelActions(addAccount: { _ in }, openSettings: {}, startKeepOpen: {}, extendKeepOpen: {},
                                    lock: {}, unlock: {}, close: {})

        for theme in themes {
            // Codes are live; each theme starts with enough time left that no countdown is caught expiring.
            while !(10...29).contains(TOTP.secondsRemaining(at: .now, period: 30)) {
                try? await Task.sleep(for: .milliseconds(250))
            }
            model.settings.theme = theme
            let appearance = theme.appearanceName ?? .aqua
            let suffix = theme.rawValue
            model.enterDemoMode(accounts: demo)
            model.setDemoState()
            model.demoHoveredID = hovered
            await capture(PanelView(actions: noAction), model: model, appearance: appearance,
                          to: output.appendingPathComponent("panel-\(suffix).png"))

            model.demoHoveredID = nil
            model.setDemoState(searchText: "cl")
            await capture(PanelView(actions: noAction), model: model, appearance: appearance,
                          to: output.appendingPathComponent("search-\(suffix).png"))

            model.setDemoState(searchText: "", copiedAccountID: demo.first { $0.0.issuer == "AWS" }?.0.id)
            await capture(PanelView(actions: noAction), model: model, appearance: appearance,
                          to: output.appendingPathComponent("copied-\(suffix).png"))

            model.lock()
            await capture(PanelView(actions: noAction), model: model, appearance: appearance,
                          to: output.appendingPathComponent("locked-\(suffix).png"))

            model.enterDemoMode(accounts: demo)
            model.setDemoState()
            await capture(VStack(spacing: 0) {
                              SegmentedControl(selection: .constant(AddAccountMode.googleImport),
                                               options: AddAccountMode.allCases.map { ($0, $0.title) })
                                  .padding(.horizontal, 20)
                                  .padding(.top, 4)
                                  .padding(.bottom, 16)
                              ImportPreview(candidates: importCandidates(), issues: importIssues(),
                                            onBack: {}, close: {})
                          }
                              .frame(width: 480)
                              .fitsWindow()
                              .background(Theme.window)
                              .foregroundStyle(Theme.fg)
                              .tint(Theme.accent),
                          model: model, appearance: appearance, title: String(localized: "Add Account"),
                          to: output.appendingPathComponent("import-\(suffix).png"))

            await capture(AddAccountView(initialMode: .manual, close: {}), model: model, appearance: appearance,
                          title: String(localized: "Add Account"), to: output.appendingPathComponent("manual-\(suffix).png"))

            for pane in SettingsPane.allCases {
                model.settings.settingsPane = pane
                await capture(SettingsView(), model: model, appearance: appearance, title: String(localized: pane.title),
                              to: output.appendingPathComponent("settings-\(pane.rawValue)-\(suffix).png"))
            }
        }
        UserDefaults.standard.removePersistentDomain(forName: settingsSuite)
        print("Wrote screenshots to \(output.path)")
        NSApp.terminate(nil)
    }

    /// Hosts the view in an off-screen window and caches its display. With a
    /// `title`, the whole window (title bar included) is captured.
    private static func capture(_ view: some View, model: AppModel, appearance: NSAppearance.Name,
                                title: String? = nil, to url: URL) async {
        let host = NSHostingController(rootView: view.environment(model))
        let window = NSWindow(contentViewController: host)
        window.styleMask = title == nil ? [.borderless] : [.titled, .closable]
        window.title = title ?? ""
        window.titlebarAppearsTransparent = true
        window.backgroundColor = (title == nil ? Theme.panelNS : Theme.windowNS)
        window.appearance = NSAppearance(named: appearance)
        if title != nil { window.showCenteredTitle() }
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        if title == nil {
            try? await Task.sleep(for: .milliseconds(700))
        } else if await !focus(window) {
            print("\(url.lastPathComponent) shows an inactive window: another app kept the focus.")
        }
        // Hiding the last window gives the focus back to another app, so the
        // previous one stays until this one has it.
        previousWindow?.orderOut(nil)
        previousWindow = window

        let target = title == nil ? host.view : (window.contentView?.superview ?? host.view)
        target.layoutSubtreeIfNeeded()
        let bounds = target.bounds
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * scale),
                                         pixelsHigh: Int(bounds.height * scale), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            print("Could not capture \(url.lastPathComponent): empty view (\(bounds.size))")
            return
        }
        rep.size = bounds.size
        target.cacheDisplay(in: bounds, to: rep)
        do {
            try rep.representation(using: .png, properties: [:])?.write(to: url)
        } catch {
            print("Could not write \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private static var previousWindow: NSWindow?

    /// Makes the window the active one and checks that it still is once its content has
    /// settled, because an inactive window has grey buttons. Only one app has the focus,
    /// so runs whose windows end up in the README or the App Store can't work side by side.
    private static func focus(_ window: NSWindow) async -> Bool {
        for _ in 0..<5 {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            try? await Task.sleep(for: .milliseconds(700))
            if NSApp.isActive, window.isKeyWindow { return true }
        }
        return false
    }

    // MARK: Demo data (random secrets, made-up account names)

    private static func secret() -> Data { Data((0..<20).map { _ in UInt8.random(in: 0...255) }) }

    private static func demoAccounts() -> [(Account, secret: Data)] {
        let rows: [(String, String, Bool)] = [
            ("GitHub", "alex@example.com", true),
            ("Google", "alex.morgan@example.com", true),
            ("AWS", "root · production", false),
            ("Cloudflare", "alex@example.com", false),
            ("Figma", "alex@studio.example", false),
            ("Linear", "alex@studio.example", false),
            ("npm", "alexmorgan", false),
            ("Proton", "alex@proton.example", false),
            ("Stripe", "billing@studio.example", false),
        ]
        return rows.enumerated().map { index, row in
            (Account(issuer: row.0, name: row.1, isPinned: row.2, sortIndex: index), secret())
        }
    }

    private static func importCandidates() -> [ImportCandidate] {
        [("Dropbox", "alex@example.com", OTPParameters.standard),
         ("Discord", "alexmorgan", .standard),
         ("1Password", "alex@example.com", .standard),
         ("Coinbase", "alex@example.com", OTPParameters(algorithm: .sha256, digits: 8, period: 30)),
         ("Tailscale", "alex@example.com", .standard)]
            .map { ImportCandidate(issuer: $0.0, name: $0.1, parameters: $0.2, secret: SensitiveBytes(bytes: secret())) }
    }

    private static func importIssues() -> [ImportIssue] {
        [ImportIssue(label: "Steam", reason: .counterBased)]
    }
}
#endif
