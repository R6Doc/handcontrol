import Foundation

/// Output of any hand tracker. Contains no Vision types, so cursor/gesture code
/// downstream never depends on which detector produced it.
struct HandTrackingResult: Sendable {
    /// Empty when no hand is visible. Up to `HandTracker.maxHands`.
    let hands: [HandLandmarks]
    /// Size in pixels of the analysed frame (needed to place the overlay).
    let imageSize: CGSize
    /// Host-clock time the frame was captured.
    let captureTime: CFTimeInterval
    /// Capture -> result, in milliseconds. This is the number that matters, not FPS.
    let latencyMs: Double
    /// Time spent inside the tracker only, in milliseconds.
    let processingMs: Double
    /// Smoothed frames-per-second actually processed.
    let fps: Double
}

struct TrackingStats: Equatable, Sendable {
    var fps: Double = 0
    var latencyMs: Double = 0
    var processingMs: Double = 0
    /// Mean confidence across detected hands.
    var confidence: Float = 0
    var handCount = 0
}
