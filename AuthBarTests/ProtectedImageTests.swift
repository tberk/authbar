import AppKit
import AuthBarCore
import AVFoundation
import SwiftUI
import Testing
@testable import AuthBar

/// The app never asks for screen recording access. Check the actual layer and
/// its lifetime with synthetic frames, without capturing the user's desktop.
@MainActor
struct ProtectedImageTests {
    @Test func replacingAndClearingAFrame() throws {
        let view = ProtectedImage.FrameView(frame: NSRect(x: 0, y: 0, width: 80, height: 24))
        let first = try #require(ImageRenderer(content: Color.green.frame(width: 80, height: 24)).cgImage)
        let second = try #require(ImageRenderer(content: Color.blue.frame(width: 80, height: 24)).cgImage)
        #expect(view.show(first))
        let oldLayer = try #require(view.layer as? AVSampleBufferDisplayLayer)
        #expect(oldLayer.preventsCapture)
        #expect(view.hitTest(NSPoint(x: 10, y: 10)) == nil)
        #expect(view.show(second))
        let newLayer = try #require(view.layer as? AVSampleBufferDisplayLayer)
        #expect(newLayer !== oldLayer)
        #expect(newLayer.preventsCapture)
        #expect(!newLayer.preventsDisplaySleepDuringVideoPlayback)
        #expect(view.image === second)
        view.clear()
        #expect(view.image == nil)
        #expect(!(view.layer is AVSampleBufferDisplayLayer))
    }

    #if DEBUG
    @Test func delayedKeychainReadReservesSpaceThenShowsProtectedCode() async throws {
        let account = Account(issuer: "Example", name: "work", parameters: .init(digits: 8))
        let gate = StoreGate()
        gate.arm()
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read { gate.pause() }
            })
        })
        #expect(await model.unlock())
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        let host = NSHostingController(rootView: CodeView(account: account).fixedSize().environment(model))
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        defer { window.close() }

        try await gate.waitForCall()
        try await expectFrames(0, in: host.view)
        let loadingWidth = host.view.fittingSize.width
        gate.release()
        try await expectFrames(1, in: host.view)
        #expect(abs(host.view.fittingSize.width - loadingWidth) <= 1)
    }

    @Test func panelAndTransferFramesAreProtected() async throws {
        let model = AppModel()
        let account = Account(issuer: "Example", name: "test")
        model.enterDemoMode(accounts: [(account, Data(repeating: 1, count: 20))])
        model.surfaceDidAppear(isPanel: true)
        let host = NSHostingController(rootView: VStack {
            CodeView(account: account)
            CodeView(account: account, stacked: true)
            QRCodeImage(payload: Data("QR display test".utf8))
        }.frame(width: 340, height: 440).environment(model))
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        defer { window.close() }

        try await expectFrames(3, in: host.view)
        model.surfaceDidDisappear(isPanel: true)
        try await expectFrames(1, in: host.view)
    }

    private func expectFrames(_ count: Int, in view: NSView) async throws {
        func frames(_ view: NSView) -> [AVSampleBufferDisplayLayer] {
            if let layer = view.layer as? AVSampleBufferDisplayLayer { return [layer] }
            return view.subviews.flatMap { frames($0) }
        }
        for _ in 0..<50 {
            let layers = frames(view)
            if layers.count == count {
                #expect(layers.allSatisfy { $0.preventsCapture })
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("Expected \(count) protected frames, found \(frames(view).count)")
    }
    #endif
}
