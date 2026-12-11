import AppKit
import SwiftUI

extension NSWindow {
    /// Brings the window to the front and makes it key.
    ///
    /// `NSApp.activate()` is only a request. System prompts (Touch ID, camera
    /// permission) hand focus back to the previously active app when they
    /// close, and a request made around then can be refused, leaving the
    /// window behind that app. `orderFrontRegardless()` keeps it visible anyway.
    func bringToFront() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
    }
}

/// Holds the window a SwiftUI view is in, without making SwiftUI observe it.
///
/// Main-actor isolated, like the `NSWindow` it holds and the views that own it.
@MainActor
final class HostWindow {
    weak var window: NSWindow?

    func bringToFront() { window?.bringToFront() }
}

extension View {
    /// Records the window this view is placed in into `host`.
    func hostWindow(_ host: HostWindow) -> some View {
        background(HostWindowReader(host: host))
    }
}

private struct HostWindowReader: NSViewRepresentable {
    let host: HostWindow

    func makeNSView(context: Context) -> NSView { Reader(host: host) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Reader: NSView {
        let host: HostWindow

        init(host: HostWindow) {
            self.host = host
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            host.window = window
        }
    }
}
