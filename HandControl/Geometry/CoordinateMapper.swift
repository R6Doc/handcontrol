import CoreGraphics

/// Converts a landmark in camera space into a point on the screen.
/// Only the central "active region" of the camera view is used, so you can reach
/// every screen edge without stretching your arm to the edge of the frame.
struct CoordinateMapper: Sendable {
    /// Normalized, mirrored, top-left-origin image space.
    var activeRegion = CGRect(x: 0.15, y: 0.2, width: 0.7, height: 0.6)
    /// Must match the preview, so moving your hand right moves the cursor right.
    var mirrored = true

    func screenPoint(for landmark: Landmark, in bounds: CGRect) -> CGPoint {
        let nx = mirrored ? 1 - landmark.x : landmark.x
        let ny = 1 - landmark.y   // Vision is bottom-left origin
        let u = min(max((nx - activeRegion.minX) / activeRegion.width, 0), 1)
        let v = min(max((ny - activeRegion.minY) / activeRegion.height, 0), 1)
        return CGPoint(x: bounds.minX + u * (bounds.width - 1),
                       y: bounds.minY + v * (bounds.height - 1))
    }
}
