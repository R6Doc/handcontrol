import Vision

/// Apple Vision hand-pose tracker. Call `track(_:)` from a single queue only
/// (the camera output queue); it blocks until Vision finishes, which together with
/// `alwaysDiscardsLateVideoFrames` means stale frames are dropped, never queued.
final class HandTracker: @unchecked Sendable {
    static let maxHands = 2

    private let request: VNDetectHumanHandPoseRequest = {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = HandTracker.maxHands
        return request
    }()

    // Touched only from the camera queue.
    private var lastFrameTime: CFTimeInterval?
    private var smoothedFPS: Double = 0

    func track(_ frame: CameraFrame) -> HandTrackingResult {
        let start = CameraFrame.now()

        // The Mac camera delivers upright landscape buffers; the preview is mirrored in the UI only.
        let handler = VNImageRequestHandler(cvPixelBuffer: frame.pixelBuffer, orientation: .up, options: [:])
        try? handler.perform([request])

        var hands: [HandLandmarks] = []
        for observation in request.results ?? [] {
            guard let recognized = try? observation.recognizedPoints(.all) else { continue }
            var points: [HandJoint: Landmark] = [:]
            for joint in HandJoint.allCases {
                guard let point = recognized[joint.visionName], point.confidence > 0 else { continue }
                points[joint] = Landmark(x: point.location.x, y: point.location.y, confidence: point.confidence)
            }
            guard !points.isEmpty else { continue }
            let side: HandSide = switch observation.chirality {
            case .left: .left
            case .right: .right
            default: .unknown
            }
            hands.append(HandLandmarks(points: points, side: side))
        }

        let end = CameraFrame.now()
        return HandTrackingResult(
            hands: hands,
            imageSize: CGSize(width: frame.width, height: frame.height),
            captureTime: frame.captureTime,
            latencyMs: (end - frame.captureTime) * 1000,
            processingMs: (end - start) * 1000,
            fps: tickFPS(at: end)
        )
    }

    private func tickFPS(at now: CFTimeInterval) -> Double {
        defer { lastFrameTime = now }
        guard let last = lastFrameTime, now > last else { return smoothedFPS }
        let instantaneous = 1 / (now - last)
        smoothedFPS = smoothedFPS == 0 ? instantaneous : smoothedFPS * 0.9 + instantaneous * 0.1
        return smoothedFPS
    }
}
