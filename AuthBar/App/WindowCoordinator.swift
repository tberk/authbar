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
        if let addWindow {
            present(addWindow)
            return
        }
        Task { [weak self] in
            guard let self, await model.unlock() else { return }
            let view = AddAccountView(initialMode: mode, close: { [weak self] in self?.addWindow?.close() })
                .environment(model)
            let window = makeWindow(title: "Add Account", content: view)
            addWindow = window
            model.surfaceDidAppear()
            present(window)
        }
    }

    func showExport() {
        if let exportWindow {
            present(exportWindow)
            return
        }
        Task { [weak self] in
            guard let self, await model.unlock() else { return }
            let view = ExportView(close: { [weak self] in self?.exportWindow?.close() }).environment(model)
            let window = makeWindow(title: "Export Accounts", content: view)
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
            settingsWindow = makeWindow(title: "AuthBar Settings", content: view.environment(model))
            model.surfaceDidAppear()
        }
        present(settingsWindow!)
    }

    /// The title bar shows the window background, which SwiftUI doesn't repaint.
    func themeDidChange() {
        for window in [addWindow, exportWindow, settingsWindow] { window?.backgroundColor = Theme.panelNS }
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
        window.backgroundColor = Theme.panelNS
        window.isReleasedWhenClosed = false
        window.sharingType = .none
        window.delegate = self
        window.center()
        return window
    }

    private func present(_ window: NSWindow) {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === addWindow { addWindow = nil }
        if window === exportWindow { exportWindow = nil }
        if window === settingsWindow { settingsWindow = nil }
        model.surfaceDidDisappear()
    }
}
