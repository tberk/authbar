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

/// One at a time: they share the made-up displays and the double click's length.
@MainActor
@Suite(.serialized)
struct SettingsWindowTests {
    /// The raw values are stored in user defaults, so renaming one would forget the last pane.
    @Test func rawValuesAreStable() {
        #expect(SettingsPane.allCases.map(\.rawValue) == ["general", "appearance", "backup", "about"])
    }

    /// Security was a pane of its own before it moved into General.
    @Test func aPaneThatIsGoneOpensGeneral() throws {
        let suite = "AuthBarTests.settingsPane"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("security", forKey: "settingsPane")
        #expect(AppSettings(defaults: defaults).settingsPane == .general)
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
        let actions = PanelActions(addAccount: { _ in }, openSettings: {},
                                   startKeepOpen: {}, extendKeepOpen: {}, lock: {}, unlock: {}, close: {})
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
        let actions = PanelActions(addAccount: { _ in }, openSettings: {},
                                   startKeepOpen: {}, extendKeepOpen: {}, lock: {}, unlock: {}, close: {})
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
        let settleTime = SecondClickGuard.settleTime
        SecondClickGuard.settleTime = 2
        defer {
            SecondClickGuard.settleTime = settleTime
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
        let actions = PanelActions(addAccount: { _ in }, openSettings: {}, startKeepOpen: { starts += 1 },
                                   extendKeepOpen: {}, lock: { locks += 1 }, unlock: {}, close: {})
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

        try await Task.sleep(for: .seconds(SecondClickGuard.settleTime))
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

    enum PanelStyle: CaseIterable { case tiles, list, compactList }

    /// Starting and extending "keep open" replaces the session behind the list. Building the list
    /// again, or hiding its scroll bar meanwhile, makes the codes flash and change size.
    @Test(arguments: PanelStyle.allCases)
    func keepOpenLeavesTheListInPlace(_ style: PanelStyle) async throws {
        try await withPanel(style) { model, window in
            let view = try #require(window.contentView)
            let list = try #require(scrollView(in: view))
            list.contentView.scroll(to: NSPoint(x: 0, y: 120))
            list.reflectScrolledClipView(list.contentView)
            try await Task.sleep(for: .milliseconds(200))
            let visible = list.contentView.bounds
            try #require(visible.minY > 0)
            try #require(list.hasVerticalScroller)

            @MainActor func expectNoChange(during operation: @escaping @MainActor () async -> Bool) async throws {
                let result = Task { await operation() }
                for _ in 0..<60 {
                    try #require(scrollView(in: view) === list, "the list was built again")
                    try #require(list.hasVerticalScroller, "the scroll bar went away")
                    try #require(list.contentView.bounds == visible)
                    try await Task.sleep(for: .milliseconds(5))
                }
                #expect(await result.value)
            }
            try await expectNoChange { await model.startKeepOpen() }
            try await expectNoChange { await model.extendKeepOpen() }
        }
    }

    #if DEBUG
    @Test(arguments: PanelStyle.allCases)
    func keepOpenLoadsTheVisibleCodeAgain(_ style: PanelStyle) async throws {
        try await withPanel(style) { model, _ in
            let account = try #require(model.visibleAccounts.first)
            @MainActor func expectCode() async throws {
                for _ in 0..<100 where model.cachedCode(for: account, at: .now) == nil {
                    try await Task.sleep(for: .milliseconds(20))
                }
                #expect(model.cachedCode(for: account, at: .now) != nil)
                #expect(model.errorMessage == nil)
            }
            model.demoHoveredID = account.id
            try await expectCode()
            // Right after unlocking, the same session goes on.
            try #require(await model.startKeepOpen())
            #expect(model.cachedCode(for: account, at: .now) == nil)
            try await expectCode()
            // The screen was locked in between, so a new session takes over.
            model.systemDidLock(.away)
            try #require(await model.extendKeepOpen())
            #expect(model.cachedCode(for: account, at: .now) == nil)
            try await expectCode()
            // Ending it locks AuthBar.
            model.lock()
            #expect(model.cachedCode(for: account, at: .now) == nil)
            try #require(await model.unlock())
            try await expectCode()
        }
    }
    #endif

    /// The tiles stay on screen while "keep open" is set up, but don't react. Only the tiles: the
    /// rows of a `List` never see a made-up click.
    @Test func tilesIgnoreClicksDuringSetup() async throws {
        let gate = StoreGate()
        try await withPanel(.tiles, beforeRead: { gate.pause() }) { model, window in
            @MainActor func clickFirstTile() async throws {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = try #require(NSEvent.mouseEvent(
                        with: type, location: NSPoint(x: 50, y: 445), modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                    window.sendEvent(event)
                }
            }
            gate.arm()
            let start = Task { await model.startKeepOpen() }
            try await gate.waitForCall()
            try await Task.sleep(for: .milliseconds(100)) // for the panel to catch up
            try await clickFirstTile()
            gate.release()
            #expect(await start.value)
            try await Task.sleep(for: .milliseconds(200))
            #expect(model.copiedAccountID == nil)
            // The same click works once setup is over, so the check above means something.
            try await clickFirstTile()
            for _ in 0..<100 where model.copiedAccountID == nil { try await Task.sleep(for: .milliseconds(20)) }
            #expect(model.copiedAccountID != nil)
        }
    }

    /// Shows the unlocked panel out of sight, with more accounts than fit and its own preferences.
    private func withPanel(_ style: PanelStyle, beforeRead: @escaping @Sendable () -> Void = {},
                           _ body: @MainActor (AppModel, NSWindow) async throws -> Void) async throws {
        let (theme, accent, density) = (Theme.choice, ThemeState.shared.accent, Theme.density)
        let suite = "AuthBarTests.keepOpenPanel.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            Theme.apply(theme)
            Theme.apply(accent: accent)
            Theme.apply(density: density)
        }
        let settings = AppSettings(defaults: defaults)
        settings.layout = style == .tiles ? .tiles : .list
        settings.density = style == .compactList ? .compact : .comfortable
        // A long period, so that a code hardly ever runs out and loads again by itself during a test.
        let accounts = (0..<60).map { Account(issuer: "Example \($0)", name: "work", parameters: .init(period: 300)) }
        let model = AppModel(settings: settings, clipboard: Clipboard(pasteboard: .withUniqueName()), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore(accounts) { if $0 == .read { beforeRead() } })
        })
        defer { model.lock() }
        try #require(await model.unlock())
        model.surfaceDidAppear(isPanel: true)
        let actions = PanelActions(addAccount: { _ in }, openSettings: {}, startKeepOpen: {},
                                   extendKeepOpen: {}, lock: {}, unlock: {}, close: {})
        let window = KeyWindow(contentRect: NSRect(origin: .zero, size: PanelView.size),
                               styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: PanelView(actions: actions).environment(model))
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(300))
        try await body(model, window)
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        (view as? NSScrollView) ?? view.subviews.lazy.compactMap { scrollView(in: $0) }.first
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
        // On a display scaled to less than that, a tall pane scrolls.
        #expect(heights.values.allSatisfy { $0 > 100 && $0 < 720 }, "\(heights)")
        // Each pane has its own height: none is padded out to the tallest.
        #expect(Set(heights.values).count == SettingsPane.allCases.count, "\(heights)")
    }

    /// The Add Account and Export windows are as tall as what they show, and a long import scrolls.
    @Test func addAndExportFollowTheirContent() async throws {
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([Account(issuer: "Example", name: "work")]))
        })
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        try #require(await model.unlock())
        func height(of view: some View) async throws -> CGFloat {
            let window = NSWindow(contentViewController: NSHostingController(rootView: view.environment(model)))
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
            window.orderFrontRegardless()
            defer { window.close() }
            return try await settledHeight(of: window)
        }
        func preview(_ count: Int) -> some View {
            ImportPreview(candidates: (0..<count).map {
                ImportCandidate(issuer: "Example \($0)", name: "home", parameters: .standard,
                                secret: SensitiveBytes(bytes: [1, 2, 3]))
            }, issues: [], onBack: nil, close: {})
            .frame(width: 480)
            .fitsWindow()
        }
        let restore = try await height(of: AddAccountView(initialMode: .backup, close: {}))
        let manual = try await height(of: AddAccountView(initialMode: .manual, close: {}))
        let export = try await height(of: ExportView(close: {}))
        #expect(restore > 150 && restore < export && export < manual && manual < 620, "\(restore) \(export) \(manual)")
        let one = try await height(of: preview(1))
        let three = try await height(of: preview(3))
        #expect(abs(three - one - 2 * 49) < 1, "two more rows and their dividers: \(one) \(three)")
        #expect(try await height(of: preview(200)) < 600)
    }

    /// A taller pane may not push the window's bottom edge off the display.
    @Test func windowStaysOnTheDisplay() async throws {
        let (theme, accent, density) = (Theme.choice, ThemeState.shared.accent, Theme.density)
        let suite = "AuthBarTests.settingsWindow"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            Theme.apply(theme)
            Theme.apply(accent: accent)
            Theme.apply(density: density)
        }
        let model = AppModel(settings: AppSettings(defaults: defaults))
        model.settings.settingsPane = .backup
        let coordinator = WindowCoordinator(model: model)
        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
        coordinator.showSettings()
        let window = try #require(NSApp.windows.first { !before.contains(ObjectIdentifier($0)) && $0.isVisible })
        defer { window.close() }
        let short = try await settledHeight(of: window)
        let visible = try #require(window.screen).visibleFrame
        window.setFrameOrigin(NSPoint(x: visible.minX, y: visible.minY))
        model.settings.settingsPane = .appearance
        #expect(try await settledHeight(of: window, changingFrom: short) > short)
        #expect(window.frame.minY >= visible.minY - 0.5 && window.frame.maxY <= visible.maxY + 0.5,
                "\(window.frame) in \(visible)")
    }

    /// A window at the bottom of the display grows upwards, so the button that confirms ends up
    /// where "Turn on…" was. The second click of a double click may not press it.
    @Test func confirmationIgnoresADoubleClick() async throws {
        let settleTime = SecondClickGuard.settleTime
        SecondClickGuard.settleTime = 2
        defer { SecondClickGuard.settleTime = settleTime }
        let edge = try leftEdge()
        let display = NSRect(x: edge.x - 1000, y: edge.y, width: 1000, height: 750)
        try await withSettings(on: .general, displays: [display]) { model, window in
            window.setFrameOrigin(NSPoint(x: edge.x - 440, y: display.minY))
            let short = try await settledHeight(of: window)
            @MainActor func click(_ point: NSPoint) async throws {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = try #require(NSEvent.mouseEvent(
                        with: type, location: window.convertPoint(fromScreen: point), modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                    window.sendEvent(event)
                }
                try await Task.sleep(for: .milliseconds(120))
            }
            // Up along the trailing edge, over the warning, until "Turn on…" is hit.
            var button = NSPoint(x: window.frame.maxX - 60, y: display.minY + 30)
            while try #require(window.contentView).frame.height == short {
                button.y += 6
                try #require(button.y < display.minY + 200, "no button found")
                try await click(button)
            }
            button.y += 9 // from its bottom edge to its middle, where people click
            #expect(try await settledHeight(of: window) > short)
            // On a display that isn't Retina, rounding to whole points can leave it a point off.
            #expect(abs(window.frame.minY - display.minY) <= 1, "it grew upwards: \(window.frame), was \(short)")
            try await click(button)
            try await Task.sleep(for: .milliseconds(200))
            #expect(model.keepOpenUntil == nil)
            // The confirming button really is there: once the guard is over, the same click starts it.
            try await Task.sleep(for: .seconds(SecondClickGuard.settleTime))
            try await click(button)
            for _ in 0..<100 where model.keepOpenUntil == nil { try await Task.sleep(for: .milliseconds(20)) }
            #expect(model.keepOpenUntil != nil)
        }
    }

    /// An open pane starts to scroll when its window moves to a display it is too tall for.
    @Test func paneFollowsTheDisplay() async throws {
        let edge = try leftEdge()
        let tall = NSRect(x: edge.x - 1000, y: edge.y, width: 1000, height: 750)
        let small = NSRect(x: edge.x, y: edge.y, width: 1000, height: 500)
        try await withSettings(on: .appearance, displays: [tall, small]) { _, window in
            window.setFrameOrigin(NSPoint(x: edge.x - 440, y: tall.minY))
            let full = try await settledHeight(of: window)
            #expect(full > small.height)
            window.setFrameOrigin(NSPoint(x: small.minX, y: small.maxY - window.frame.height))
            _ = try await settledHeight(of: window, changingFrom: full)
            #expect(abs(window.frame.height - small.height) < 1)
            window.setFrameOrigin(NSPoint(x: edge.x - 440, y: tall.minY))
            #expect(try await settledHeight(of: window, changingFrom: small.height) == full)
        }
    }

    /// With Reduce Motion the window grows in one step, which can put most of it on a display
    /// below. It still belongs to the one its title bar is on.
    @Test func growingOntoADisplayBelowMovesBackUp() async throws {
        let edge = try leftEdge()
        let upper = NSRect(x: edge.x - 1000, y: edge.y, width: 1000, height: 750)
        let lower = upper.offsetBy(dx: 0, dy: -750)
        try await withSettings(on: .appearance, displays: [upper, lower]) { _, window in
            _ = try await settledHeight(of: window)
            window.setFrameOrigin(NSPoint(x: edge.x - 440, y: upper.minY + 290 - window.frame.height))
            window.delegate?.windowDidResize?(Notification(name: NSWindow.didResizeNotification, object: window))
            #expect(window.frame.minY == upper.minY)
            #expect(window.frame.maxY <= upper.maxY)
        }
    }

    /// The bottom left corner of the leftmost display. macOS keeps 40 pt of a window with a title
    /// bar on a real display, so the made-up ones start here, where the rest is out of sight.
    private func leftEdge() throws -> NSPoint {
        try #require(NSScreen.screens.min { $0.frame.minX < $1.frame.minX }).visibleFrame.origin
    }

    /// Opens Settings on made-up displays and with its own preferences.
    private func withSettings(on pane: SettingsPane, displays: [NSRect],
                              _ body: @MainActor (AppModel, NSWindow) async throws -> Void) async throws {
        let (theme, accent, density, all) = (Theme.choice, ThemeState.shared.accent, Theme.density, Display.all)
        let suite = "AuthBarTests.settingsDisplays.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        Display.all = { displays.map { Display(frame: $0, visibleFrame: $0) } }
        defer {
            Display.all = all
            defaults.removePersistentDomain(forName: suite)
            Theme.apply(theme)
            Theme.apply(accent: accent)
            Theme.apply(density: density)
        }
        let model = AppModel(settings: AppSettings(defaults: defaults), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore())
        })
        defer { model.lock() }
        model.settings.settingsPane = pane
        let coordinator = WindowCoordinator(model: model)
        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
        coordinator.showSettings()
        let window = try #require(NSApp.windows.first { !before.contains(ObjectIdentifier($0)) && $0.isVisible })
        defer { window.close() }
        try await body(model, window)
    }

    /// The window moves up only as far as it has to, and its title bar stays reachable.
    @Test func raisesAWindowIntoTheDisplay() {
        let display = NSRect(x: 0, y: 70, width: 1440, height: 800)
        func raised(y: CGFloat, height: CGFloat) -> CGFloat {
            NSRect(x: 10, y: y, width: 480, height: height).raised(into: display).minY
        }
        #expect(raised(y: 200, height: 400) == 200) // already inside
        #expect(raised(y: 20, height: 400) == 70) // up to the bottom edge
        #expect(raised(y: 20, height: 900) == 20) // taller than the display: its top is already past it
        #expect(raised(y: -100, height: 900) == -30) // only until the top edges meet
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
