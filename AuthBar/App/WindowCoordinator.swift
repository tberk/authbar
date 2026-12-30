import AppKit
import SwiftUI

/// Shows the Add Account, Export and Settings windows (an agent app has no main window).
@MainActor
final class WindowCoordinator: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var addWindow: NSWindow?
    private var exportWindow: NSWindow?
    private var settingsWindow: NSWindow?

    init(model: AppModel) { self.model = model }

    func showAddAccount(mode: AddAccountMode) {
        model.enforceDeadline()
        if let addWindow {
            present(addWindow)
            return
        }
        afterUnlock { [weak self] in
            guard let self else { return }
            let view = AddAccountView(initialMode: mode, close: { [weak self] in self?.addWindow?.close() })
                .environment(model)
            let window = makeWindow(title: String(localized: "Add Account"), content: view)
            addWindow = window
            model.surfaceDidAppear()
            present(window)
        }
    }

    func showExport() {
        model.enforceDeadline()
        if let exportWindow {
            present(exportWindow)
            return
        }
        afterUnlock { [weak self] in
            guard let self else { return }
            let view = ExportView(close: { [weak self] in self?.exportWindow?.close() }).environment(model)
            let window = makeWindow(title: String(localized: "Export Accounts"), content: view)
            exportWindow = window
            model.surfaceDidAppear()
            present(window)
        }
    }

    func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView(actions: .init(
                exportAccounts: { [weak self] in self?.showExport() },
                importBackup: { [weak self] in self?.showAddAccount(mode: .backup) }))
            // Settings shows no secrets, so it doesn't hold off the auto-lock countdown.
            // Named after its pane; SettingsView renames it as the pane changes.
            settingsWindow = makeWindow(title: String(localized: model.settings.settingsPane.title),
                                        content: view.environment(model))
        }
        present(settingsWindow!)
    }

    /// The title bar shows the window background, which SwiftUI doesn't repaint.
    func themeDidChange() {
        for window in [addWindow, exportWindow, settingsWindow] {
            window?.backgroundColor = Theme.windowNS
            window?.restyleCenteredTitle()
        }
    }

    /// Windows that can show or create secrets close as soon as the app locks.
    func closeSensitiveWindows() {
        addWindow?.close()
        exportWindow?.close()
    }

    private func makeWindow(title: String, content: some View) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.styleMask = [.titled, .closable]
        // The title bar blends into the themed content below it.
        window.titlebarAppearsTransparent = true
        window.backgroundColor = Theme.windowNS
        window.showCenteredTitle()
        window.isReleasedWhenClosed = false
        window.sharingType = .none
        window.delegate = self
        window.center()
        return window
    }

    /// Runs `body` right away when already unlocked, so the window opens in the
    /// same turn as the click (while AuthBar is still the active app); otherwise
    /// after authentication succeeds.
    private func afterUnlock(_ body: @escaping @MainActor () -> Void) {
        if model.isUnlocked {
            body()
            return
        }
        Task {
            guard await model.unlock() else { return }
            body()
        }
    }

    /// Brought up even if activation is refused (the panel just closed, or a
    /// Touch ID prompt took focus), so a window never opens behind another app.
    private func present(_ window: NSWindow) {
        window.bringToFront()
    }

    /// Settings grows at its bottom edge when a taller pane opens, which may reach past the display.
    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === settingsWindow,
              let visible = Display.holdingTitleBar(of: window)?.visibleFrame else { return }
        let origin = window.frame.raised(into: visible).origin
        if origin != window.frame.origin { window.setFrameOrigin(origin) }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === addWindow { addWindow = nil }
        if window === exportWindow { exportWindow = nil }
        if window === settingsWindow {
            settingsWindow = nil
            return // never counted as a surface
        }
        model.surfaceDidDisappear()
    }
}

/// A display's frames, as `NSScreen` gives them.
struct Display {
    var frame: NSRect
    var visibleFrame: NSRect

    /// Tests put displays of their own here.
    @MainActor static var all: () -> [Display] = {
        NSScreen.screens.map { Display(frame: $0.frame, visibleFrame: $0.visibleFrame) }
    }

    /// The display most of the window's title bar is on. `NSWindow.screen` goes by the whole window,
    /// so one that grows downwards onto a display below would count as being there.
    @MainActor static func holdingTitleBar(of window: NSWindow) -> Display? {
        let frame = window.frame
        let titleBar = NSRect(x: frame.minX, y: frame.maxY - 28, width: frame.width, height: 28)
        func area(_ display: Display) -> CGFloat {
            let shared = display.frame.intersection(titleBar)
            return shared.width * shared.height
        }
        return all().filter { area($0) > 0 }.max { area($0) < area($1) }
    }
}

extension NSRect {
    /// The frame moved up until its bottom edge is inside `visible`, but never so far that the
    /// top edge, where a window has its title bar, leaves it.
    func raised(into visible: NSRect) -> NSRect {
        guard minY < visible.minY else { return self }
        return offsetBy(dx: 0, dy: max(0, min(visible.minY, visible.maxY - height) - minY))
    }
}

extension NSWindow {
    private static let centeredTitleID = NSUserInterfaceItemIdentifier("AuthBar.centeredTitle")

    /// Replaces the system title (leading-aligned, system font) with a centred
    /// one in the theme's type. `title` stays set for VoiceOver and Mission Control.
    func showCenteredTitle() {
        guard let titlebar = standardWindowButton(.closeButton)?.superview else { return }
        titleVisibility = .hidden
        // An empty compact toolbar is what makes the title bar taller.
        toolbar = NSToolbar()
        toolbarStyle = .unifiedCompact
        let label = NSTextField(labelWithString: title)
        label.identifier = Self.centeredTitleID
        label.setAccessibilityElement(false)
        label.translatesAutoresizingMaskIntoConstraints = false
        titlebar.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: titlebar.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: titlebar.centerYAnchor),
        ])
        restyleCenteredTitle()
    }

    /// The label is AppKit, so it doesn't follow SwiftUI's theme redraws, or a
    /// change of `title`.
    func restyleCenteredTitle() {
        guard let titlebar = standardWindowButton(.closeButton)?.superview,
              let label = titlebar.subviews.first(where: { $0.identifier == Self.centeredTitleID }) as? NSTextField
        else { return }
        label.stringValue = title
        label.font = Theme.monospacesTitles ? .monospacedSystemFont(ofSize: 12.5, weight: .semibold)
                                        : .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = Theme.fgNS
    }
}
