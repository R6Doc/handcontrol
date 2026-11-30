import CoreMedia
import CoreVideo

/// A single camera frame plus its capture timestamp.
/// Deliberately knows nothing about Vision, so the tracker can be swapped later (e.g. MediaPipe).
struct CameraFrame: @unchecked Sendable {
    let pixelBuffer: CVPixelBuffer
    /// Capture time in seconds on the host clock (same clock as `CameraFrame.now()`).
    let captureTime: CFTimeInterval

    var width: Int { CVPixelBufferGetWidth(pixelBuffer) }
    var height: Int { CVPixelBufferGetHeight(pixelBuffer) }

    init?(sampleBuffer: CMSampleBuffer) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }
        pixelBuffer = buffer
        captureTime = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
    }

    static func now() -> CFTimeInterval {
        CMTimeGetSeconds(CMClockGetTime(CMClockGetHostTimeClock()))
    }
}
