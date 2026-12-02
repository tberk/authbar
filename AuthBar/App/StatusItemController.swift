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
            updateIcon()
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = .transient
        popover.animates = false // opens instantly
        popover.delegate = self
        popover.contentSize = PanelView.size
        popover.contentViewController = NSHostingController(
            rootView: PanelView(actions: .init(
                addAccount: { [weak self] mode in self?.openAddAccount(mode) },
                openSettings: { [weak self] in self?.openSettings() },
                exportAccounts: { [weak self] in self?.openExport() },
                lock: { [weak self] in self?.lockNow() },
                unlock: { [weak self] in Task { await self?.unlockFromPanel() } },
                quit: { NSApp.terminate(nil) },
                close: { [weak self] in self?.popover.performClose(nil) }))
            .environment(model))
        model.settings.onMenuBarIconChange = { [weak self] in self?.updateIcon() }
    }

    private func updateIcon() {
        let image = NSImage(systemSymbolName: model.settings.menuBarIcon.symbolName, accessibilityDescription: "AuthBar")
        image?.isTemplate = true
        statusItem.button?.image = image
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
        // A popover on a status item otherwise takes the menu bar's appearance
        // (dark over most wallpapers), which overrides a Light theme.
        popover.appearance = NSApp.effectiveAppearance
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        tintPopoverChrome()
        guard let window = popover.contentViewController?.view.window else { return }
        window.sharingType = .none // keep codes out of screen capture
        // After a Touch ID prompt focus may have gone back to the previous app;
        // take it back so search gets typing right away.
        window.bringToFront()
    }

    /// Paints the popover's frame (including its arrow) in the panel colour,
    /// so the themed content doesn't sit inside a differently tinted bubble.
    private func tintPopoverChrome() {
        guard let frameView = popover.contentViewController?.view.window?.contentView?.superview else { return }
        if let existing = frameView.subviews.first(where: { $0 is PopoverBackdrop }) {
            existing.needsDisplay = true // the theme may have changed since it was last shown
            return
        }
        let backdrop = PopoverBackdrop(frame: frameView.bounds)
        backdrop.autoresizingMask = [.width, .height]
        frameView.addSubview(backdrop, positioned: .below, relativeTo: frameView.subviews.first)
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

    /// Locks in place: an open panel stays up and switches to its locked screen.
    private func lockNow() {
        model.lock()
    }

    /// Unlock from the panel's own button. The system prompt can dismiss the
    /// transient panel, so bring it back once authentication succeeds.
    private func unlockFromPanel() async {
        guard await model.unlock(), !popover.isShown else { return }
        await openPanel()
    }

    // Open the window before closing the panel: closing it first leaves the
    // agent app with no window, macOS hands focus back to the previous app,
    // and the new window can end up behind it.
    private func openAddAccount(_ mode: AddAccountMode) {
        windows.showAddAccount(mode: mode)
        popover.performClose(nil)
    }

    private func openExport() {
        windows.showExport()
        popover.performClose(nil)
    }

    private func openSettings() {
        windows.showSettings()
        popover.performClose(nil)
    }

    // MARK: NSPopoverDelegate

    func popoverWillShow(_ notification: Notification) { model.surfaceDidAppear(isPanel: true) }
    func popoverDidClose(_ notification: Notification) { model.surfaceDidDisappear(isPanel: true) }
}

private final class PopoverBackdrop: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var wantsUpdateLayer: Bool { true }

    // Called again whenever the appearance flips between light and dark, and each time the panel opens.
    override func updateLayer() { layer?.backgroundColor = Theme.panelNS.cgColor }
}
