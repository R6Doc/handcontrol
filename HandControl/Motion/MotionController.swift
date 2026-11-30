import CoreGraphics

/// Smooths screen-space cursor positions. Single-queue use only.
final class MotionController {
    // Tuned in screen pixels. Phase 4 adds sensitivity/acceleration/calibration.
    private var fx = OneEuroFilter(minCutoff: 1.5, beta: 0.02)
    private var fy = OneEuroFilter(minCutoff: 1.5, beta: 0.02)

    func smooth(_ point: CGPoint, at time: Double) -> CGPoint {
        CGPoint(x: fx.filter(point.x, at: time), y: fy.filter(point.y, at: time))
    }

    /// Call whenever tracking stops so the cursor doesn't glide from a stale position.
    func reset() { fx.reset(); fy.reset() }
}
