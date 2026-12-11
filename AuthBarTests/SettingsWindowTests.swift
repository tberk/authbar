import AppKit
import SwiftUI
import Testing
@testable import AuthBar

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
