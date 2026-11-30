import AVFoundation

/// Owns the capture session. Frames are delivered on a dedicated serial queue and
/// late frames are discarded by AVFoundation, so nothing ever accumulates.
final class CameraManager: NSObject, @unchecked Sendable, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum CameraError: Error, LocalizedError {
        case accessDenied
        case noCamera
        case configurationFailed

        var errorDescription: String? {
            switch self {
            case .accessDenied: "Camera access was denied."
            case .noCamera: "No camera was found."
            case .configurationFailed: "The camera could not be configured."
            }
        }
    }

    let session = AVCaptureSession()

    /// Set once before `start()`. Called on the camera output queue, never the main thread.
    var frameHandler: (@Sendable (CameraFrame) -> Void)?

    private let sessionQueue = DispatchQueue(label: "HandControl.camera.session")
    private let outputQueue = DispatchQueue(label: "HandControl.camera.output", qos: .userInteractive)
    private var isConfigured = false

    static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    func start() async throws {
        guard await Self.requestAccess() else { throw CameraError.accessDenied }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async {
                do {
                    try self.configureIfNeeded()
                    if !self.session.isRunning { self.session.startRunning() }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }
        guard let device = AVCaptureDevice.default(for: .video) else { throw CameraError.noCamera }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        // 720p keeps Vision fast; hand landmarks don't benefit much from more pixels.
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high

        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw CameraError.configurationFailed }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: outputQueue)
        guard session.canAddOutput(output) else { throw CameraError.configurationFailed }
        session.addOutput(output)

        isConfigured = true
    }

    // MARK: AVCaptureVideoDataOutputSampleBufferDelegate

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let frame = CameraFrame(sampleBuffer: sampleBuffer) else { return }
        frameHandler?(frame)
    }
}
