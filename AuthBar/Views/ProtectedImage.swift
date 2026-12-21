import AVFoundation
import SwiftUI

/// A still frame with its own capture protection, independent of NSWindow.sharingType.
/// Never put the original image in a SwiftUI Image or an ordinary layer as a fallback.
struct ProtectedImage: NSViewRepresentable {
    let image: CGImage
    let onFailure: @MainActor () -> Void

    func makeNSView(context: Context) -> FrameView { FrameView() }

    func updateNSView(_ view: FrameView, context: Context) {
        guard view.image !== image else { return }
        if !view.show(image) {
            // SwiftUI state must change outside the view update.
            Task { @MainActor in onFailure() }
        }
    }

    static func dismantleNSView(_ view: FrameView, coordinator: ()) {
        view.clear()
    }

    @MainActor
    final class FrameView: NSView {
        private(set) weak var image: CGImage?
        private var synchronizer: AVSampleBufferRenderSynchronizer?
        private var receiver: AVSampleBufferVideoRenderer.Receiver?

        // The enclosing row or tile owns hover, click and drag.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func show(_ image: CGImage) -> Bool {
            clear()
            guard let pixels = try? ProtectedImage.pixels(for: image) else { return false }
            let display = AVSampleBufferDisplayLayer()
            display.preventsCapture = true
            display.preventsDisplaySleepDuringVideoPlayback = false
            display.videoGravity = .resizeAspect
            let sync = AVSampleBufferRenderSynchronizer()
            let receiver = sync.sampleBufferReceiver(adding: display.sampleBufferRenderer)
            let frame = CMReadySampleBuffer(pixelBuffer: pixels, presentationTimeStamp: .zero)
            guard case .enqueued = receiver.enqueueImmediately(.init(frame)) else { return false }

            self.synchronizer = sync
            self.receiver = receiver
            self.image = image
            layer = display
            wantsLayer = true
            return true
        }

        func clear() {
            layer = nil
            receiver?.flush()
            receiver = nil
            synchronizer = nil
            image = nil
        }
    }

    private static func pixels(for image: CGImage) throws -> CVReadOnlyPixelBuffer {
        var buffer = try CVMutablePixelBuffer(.init(pixelFormatType: .init(rawValue: kCVPixelFormatType_32BGRA),
                                                    size: .init(width: image.width, height: image.height)))
        try buffer.accessUnsafeMutableRawPlaneBytes { planes in
            let plane = planes[0]
            let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            guard let context = CGContext(data: plane.bytes.baseAddress, width: image.width, height: image.height,
                                          bitsPerComponent: 8, bytesPerRow: plane.properties.bytesPerRow,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)
            else { throw CocoaError(.coderInvalidValue) }
            context.setBlendMode(.copy)
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return CVReadOnlyPixelBuffer(buffer)
    }
}
