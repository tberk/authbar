import AppKit
import SwiftUI

extension View {
    /// Makes the window as tall as this view needs, but no taller than its display. What is too
    /// tall for that has to scroll, so the view needs a `ScrollView` around the part that may.
    func fitsWindow() -> some View { modifier(WindowFitting()) }
}

/// The window is as tall as its content, and grows and shrinks at its bottom edge. Its height
/// follows the content's over a moment; until it gets there the content is pinned to the top
/// and cut off below.
private struct WindowFitting: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var host = HostWindow()
    /// `nil` until the content is measured: the window opens at the height it needs.
    @State private var shownHeight: CGFloat?
    /// The usable height of the window's display. `nil` until the content is measured.
    @State private var displayHeight: CGFloat?

    func body(content: Content) -> some View {
        HeightLimit(maxHeight: room) { content }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                displayHeight = currentDisplayHeight
                withAnimation(shownHeight == nil || reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    shownHeight = height
                }
            }
            .frame(height: shownHeight, alignment: .top)
            .clipped()
            .hostWindow(host)
            // The window may move to another display, and a display may change its resolution.
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didMoveNotification)) {
                if $0.object as? NSWindow === host.window { displayHeight = currentDisplayHeight }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
                displayHeight = currentDisplayHeight
            }
    }

    /// What the window's display leaves for the content, below the title bar.
    private var room: CGFloat {
        guard let height = displayHeight ?? currentDisplayHeight else { return .infinity }
        // The title bar with its empty compact toolbar, until the window is there to be measured.
        let titleBarHeight = host.window.map { $0.frame.height - $0.contentLayoutRect.height } ?? 40
        return height - titleBarHeight
    }

    private var currentDisplayHeight: CGFloat? {
        (host.window.flatMap(Display.holdingTitleBar)?.visibleFrame ?? NSScreen.main?.visibleFrame)?.height
    }
}

/// As tall as its content would like to be, up to `maxHeight`. Unlike `frame(maxHeight:)`, it
/// also holds the content to the limit when the space around it has no height of its own.
struct HeightLimit: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.first?.sizeThatFits(.init(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: ideal.width, height: min(ideal.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
    }
}
