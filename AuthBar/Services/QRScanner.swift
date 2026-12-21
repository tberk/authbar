import AVFoundation
import Vision

/// Reads QR codes from the webcam. Frames are analysed in memory only and are
/// never written anywhere; the capture session runs only while scanning.
final class QRScanner: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum ScanError: LocalizedError {
        case denied, noCamera, configuration

        var errorDescription: String? {
            switch self {
            case .denied: String(localized: "Camera access is off. Allow AuthBar in System Settings › Privacy & Security › Camera.")
            case .noCamera: String(localized: "No camera was found.")
            case .configuration: String(localized: "The camera could not be started.")
            }
        }
    }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "AuthBar.QRScanner", qos: .userInitiated)
    private let request: VNDetectBarcodesRequest = {
        let r = VNDetectBarcodesRequest()
        r.symbologies = [.qr]
        return r
    }()
    // Permission and delivery belong to the same appearance of the scanner.
    @MainActor private var activeScan: UUID?

    // Accessed only on `queue`.
    private var frameIndex = 0
    private var handler: (@MainActor @Sendable (String) -> Void)?
    private var isConfigured = false

    /// Requests camera permission only at the moment the user starts scanning.
    static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    @MainActor
    func start(requestAccess: @MainActor () async -> Bool = QRScanner.requestAccess,
               onCode: @escaping @MainActor @Sendable (String) -> Void) async throws {
        try Task.checkCancellation()
        let scan = UUID()
        activeScan = scan
        let granted = await requestAccess()
        try Task.checkCancellation()
        guard activeScan == scan else { throw CancellationError() }
        guard granted else { throw ScanError.denied }
        let deliver: @MainActor @Sendable (String) -> Void = { [weak self] payload in
            guard self?.activeScan == scan else { return }
            onCode(payload)
        }
        // Enqueue on the main actor so a later stop always runs after this start.
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try self.configureIfNeeded()
                    self.handler = deliver
                    self.frameIndex = 0
                    if !self.session.isRunning { self.session.startRunning() }
                    cont.resume()
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
        guard activeScan == scan else { throw CancellationError() }
        if Task.isCancelled {
            stop()
            throw CancellationError()
        }
    }

    @MainActor
    func stop() {
        activeScan = nil
        queue.async {
            self.handler = nil
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }
        guard let device = AVCaptureDevice.default(for: .video) else { throw ScanError.noCamera }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .high
        guard session.canAddInput(input), session.canAddOutput(output) else { throw ScanError.configuration }
        session.addInput(input)
        session.addOutput(output)
        isConfigured = true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        // Analyse every third frame: plenty for QR codes, a third of the CPU.
        frameIndex &+= 1
        guard frameIndex % 3 == 0, let handler, let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let imageHandler = VNImageRequestHandler(cvPixelBuffer: pixels, options: [:])
        guard (try? imageHandler.perform([request])) != nil else { return }
        for observation in request.results ?? [] {
            guard let payload = observation.payloadStringValue else { continue }
            Task { @MainActor in handler(payload) }
        }
    }
}
