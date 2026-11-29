import AppKit
import SwiftUI

/// Owns the menu bar icon and the compact panel (an `NSPopover`).
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let model: AppModel
    private let windows: WindowCoordinator

    init(model: AppModel, windows: WindowCoordinator) {
        self.model = model
        self.windows = windows
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "lock.shield", accessibilityDescription: "AuthBar")
            button.image?.isTemplate = true
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = .transient
        popover.animates = false // opens instantly
        popover.delegate = self
        popover.contentSize = NSSize(width: 320, height: 420)
        popover.contentViewController = NSHostingController(
            rootView: PanelView(actions: .init(
                addAccount: { [weak self] mode in self?.openAddAccount(mode) },
                openSettings: { [weak self] in self?.openSettings() },
                lock: { [weak self] in self?.lockNow() },
                quit: { NSApp.terminate(nil) },
                close: { [weak self] in self?.popover.performClose(nil) }))
            .environment(model))
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
            return
        }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        Task { await openPanel() }
    }

    private func openPanel() async {
        // Authenticate before showing, so the system prompt never dismisses the panel.
        guard await model.unlock(), let button = statusItem.button else { return }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.sharingType = .none // keep codes out of screen capture
        popover.contentViewController?.view.window?.makeKey()
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(menuSettings), keyEquivalent: ",").target = self
        let lockItem = menu.addItem(withTitle: "Lock Now", action: #selector(menuLock), keyEquivalent: "l")
        lockItem.target = self
        lockItem.isEnabled = model.isUnlocked
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit AuthBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuSettings() { openSettings() }
    @objc private func menuLock() { lockNow() }

    private func lockNow() {
        popover.performClose(nil)
        model.lock()
    }

    private func openAddAccount(_ mode: AddAccountMode) {
        popover.performClose(nil)
        windows.showAddAccount(mode: mode)
    }

    private func openSettings() {
        popover.performClose(nil)
        windows.showSettings()
    }

    // MARK: NSPopoverDelegate

    func popoverWillShow(_ notification: Notification) { model.surfaceDidAppear(isPanel: true) }
    func popoverDidClose(_ notification: Notification) { model.surfaceDidDisappear(isPanel: true) }
}
