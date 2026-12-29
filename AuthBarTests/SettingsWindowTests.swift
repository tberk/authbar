import AppKit
import AuthBarCore
import SwiftUI
import Synchronization
import Testing
@testable import AuthBar

/// A borderless window that can still take the keyboard.
private final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

@MainActor
struct SettingsWindowTests {
    /// The raw values are stored in user defaults, so renaming one would forget the last pane.
    @Test func rawValuesAreStable() {
        #expect(SettingsPane.allCases.map(\.rawValue) == ["general", "appearance", "security", "backup", "about"])
    }

    /// The About pane's links open in the browser, so they must be web pages, over TLS.
    @Test func aboutLinksAreSecureWebPages() {
        #expect(AppLinks.website.absoluteString == "https://authbar.tberk.com")
        #expect(AppLinks.sourceCode.absoluteString == "https://github.com/tberk/authbar")
    }

    @Test func keepOpenStatesFitEveryTheme() async throws {
        let saved = Theme.choice
        defer { Theme.apply(saved) }
        let account = Account(issuer: "Example", name: "work")
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]))
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        model.surfaceDidAppear(isPanel: true)
        try #require(await model.loadCode(for: account) != nil)
        let actions = PanelActions(addAccount: { _ in }, openSettings: {}, exportAccounts: {},
                                   startKeepOpen: {}, extendKeepOpen: {}, lock: {}, unlock: {}, quit: {}, close: {})
        for theme in AppTheme.allCases {
            Theme.apply(theme)
            let states = VStack(spacing: 10) {
                KeepOpenConfirmation(isStarting: true, error: nil, cancel: {}, start: {})
                KeepOpenConfirmation(isStarting: false, error: KeychainError.corruptItem.localizedDescription,
                                     cancel: {}, start: {})
                SecuritySettings()
            }
            .frame(width: SettingsView.width - 40)
            .padding(20)
            .background(Theme.window)
            .foregroundStyle(Theme.fg)
            let candidate = ImportCandidate(issuer: "Example", name: "home", parameters: .standard,
                                            secret: SensitiveBytes(bytes: [1, 2, 3]))
            let view = NSHostingView(rootView: HStack {
                states
                PanelView(actions: actions)
                ImportPreview(candidates: [candidate], issues: [], onBack: nil, close: {})
                    .frame(width: 480, height: 520).background(Theme.window).foregroundStyle(Theme.fg)
            }.environment(model))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
            window.orderFrontRegardless()
            defer { window.close() }
            try await Task.sleep(for: .milliseconds(50))
            view.layoutSubtreeIfNeeded()
            #expect(view.fittingSize.width <= SettingsView.width + PanelView.size.width + 480 + 24)
            #expect(view.fittingSize.height < 900)
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let data = try #require(bitmap.representation(using: .png, properties: [:]))
            Attachment.record(data, named: "keep-open-\(theme.rawValue).png")
        }
    }

    /// Every state of the panel's bottom bar, in every theme. Attaches a picture
    /// of each theme; run with `-testLanguage` to check a translation.
    @Test func keepOpenBarFitsEveryTheme() async throws {
        let saved = Theme.choice
        defer { Theme.apply(saved) }
        let actions = PanelActions(addAccount: { _ in }, openSettings: {}, exportAccounts: {},
                                   startKeepOpen: {}, extendKeepOpen: {}, lock: {}, unlock: {}, quit: {}, close: {})
        /// `hoursAgo` is when the window started, so the bar shows what is left today.
        func model(hoursAgo: Double?, extended: Bool = false) async throws -> AppModel {
            let offset = Mutex(-(hoursAgo ?? 0) * 3600)
            let model = AppModel(now: { .now + .seconds(offset.withLock { $0 }) },
                                 wallNow: { .now.addingTimeInterval(offset.withLock { $0 }) },
                                 makeSession: { KeychainSession(context: TestContext(), store: TestStore()) })
            model.surfaceDidAppear(isPanel: true)
            try #require(await model.unlock())
            if hoursAgo != nil { try #require(await model.startKeepOpen()) }
            if extended { try #require(await model.extendKeepOpen()) }
            offset.withLock { $0 = 0 }
            return model
        }
        let idle = try await model(hoursAgo: nil)
        let running = try await model(hoursAgo: 17.3)
        let low = try await model(hoursAgo: 23.3)
        let extended = try await model(hoursAgo: 0.2, extended: true)
        defer { [idle, running, low, extended].forEach { $0.lock() } }
        for theme in AppTheme.allCases {
            Theme.apply(theme)
            func bar(_ model: AppModel, isConfirming: Bool = false) -> some View {
                KeepOpenBar(actions: actions, isConfirming: .constant(isConfirming))
                    .modifier(PanelFooter())
                    .frame(width: PanelView.size.width)
                    .background(Theme.panel)
                    .environment(model)
            }
            let view = NSHostingView(rootView: VStack(spacing: 8) {
                bar(idle)
                bar(idle, isConfirming: true)
                bar(running)
                bar(low)
                bar(extended)
            }.padding(8).background(.gray).tint(Theme.accent))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
            window.orderFrontRegardless()
            defer { window.close() }
            try await Task.sleep(for: .milliseconds(100))
            view.layoutSubtreeIfNeeded()
            #expect(view.fittingSize == CGSize(width: PanelView.size.width + 16, height: 5 * 54 + 4 * 8 + 16))
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let data = try #require(bitmap.representation(using: .png, properties: [:]))
            Attachment.record(data, named: "keep-open-bar-\(theme.rawValue).png")
        }
    }

    /// The first-use warning takes a second look: neither the double click that
    /// opened it nor Return in the search field may act behind it.
    @Test func firstUseWarningIgnoresDoubleClickAndReturn() async throws {
        let suite = "AuthBarTests.keepOpenWarning"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let settleTime = KeepOpenBar.settleTime
        KeepOpenBar.settleTime = 2
        defer {
            KeepOpenBar.settleTime = settleTime
            defaults.removePersistentDomain(forName: suite)
        }
        let settings = AppSettings(defaults: defaults)
        let model = AppModel(settings: settings, clipboard: Clipboard(pasteboard: .withUniqueName()), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([Account(issuer: "Example", name: "work")]))
        })
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        try #require(await model.unlock())
        var starts = 0
        var locks = 0
        let actions = PanelActions(addAccount: { _ in }, openSettings: {}, exportAccounts: {}, startKeepOpen: { starts += 1 },
                                   extendKeepOpen: {}, lock: { locks += 1 }, unlock: {}, quit: {}, close: {})
        let window = KeyWindow(contentRect: NSRect(origin: .zero, size: PanelView.size),
                               styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: PanelView(actions: actions).environment(model))
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(300))

        func click(_ x: CGFloat) async throws {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: x, y: 27), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            try await Task.sleep(for: .milliseconds(120))
        }
        func press(_ key: String, code: UInt16) async throws {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: code))
            window.sendEvent(event)
            try await Task.sleep(for: .milliseconds(200))
        }

        try await click(270) // "Keep open 24h" shows the warning
        try await click(270) // and the second click of a double click is ignored
        #expect(starts == 0)
        #expect(!settings.hasSeenKeepOpenWarning)
        try await press("\r", code: 36)
        #expect(model.copiedAccountID == nil)

        try await Task.sleep(for: .seconds(KeepOpenBar.settleTime))
        try await click(300) // "Keep open" confirms
        try await click(315) // the lock button is there now
        #expect(starts == 1)
        #expect(locks == 0)
        #expect(settings.hasSeenKeepOpenWarning)
        // The same key works again once the warning is gone, so the check above means something.
        try await press("\r", code: 36)
        for _ in 0..<100 where model.copiedAccountID == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.copiedAccountID != nil)
    }

    /// The window is as tall as the pane it shows, changes height at its bottom
    /// edge so the tabs stay under the pointer, and is named after the pane.
    @Test func windowFollowsItsPane() async throws {
        let model = AppModel()
        let savedPane = model.settings.settingsPane
        defer { model.settings.settingsPane = savedPane }
        model.settings.settingsPane = .general

        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView().environment(model)))
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        defer { window.close() }

        var heights: [SettingsPane: CGFloat] = [:]
        heights[.general] = try await settledHeight(of: window)
        let top = window.frame.maxY
        for pane in SettingsPane.allCases.dropFirst() {
            model.settings.settingsPane = pane
            heights[pane] = try await settledHeight(of: window, changingFrom: heights[.general])
            #expect(abs(window.frame.maxY - top) < 0.5, "\(pane) moved the title bar")
            #expect(window.title == String(localized: pane.title))
            // Back to General, so each change is one the wait can see.
            model.settings.settingsPane = .general
            #expect(try await settledHeight(of: window, changingFrom: heights[pane]) == heights[.general])
            #expect(abs(window.frame.maxY - top) < 0.5, "leaving \(pane) moved the title bar")
        }

        #expect(window.frame.width == SettingsView.width)
        // Every pane fits the smallest display a Mac has (the 13-inch MacBook Air's 832 pt).
        #expect(heights.values.allSatisfy { $0 > 100 && $0 < 600 }, "\(heights)")
        // Each pane has its own height: none is padded out to the tallest.
        #expect(Set(heights.values).count == SettingsPane.allCases.count, "\(heights)")
    }

    /// The content height once it has stopped changing, having first moved off
    /// `previous` when one is given.
    private func settledHeight(of window: NSWindow, changingFrom previous: CGFloat? = nil) async throws -> CGFloat {
        var last = CGFloat.nan
        var steadyFor = 0
        for _ in 0..<100 {
            try await Task.sleep(for: .milliseconds(30))
            let height = try #require(window.contentView).frame.height
            steadyFor = height == last ? steadyFor + 1 : 0
            last = height
            // Steady for longer than the resize animation takes.
            if steadyFor >= 10, height != previous { return height }
        }
        Issue.record("The window did not settle: \(last), was \(String(describing: previous))")
        return last
    }
}
