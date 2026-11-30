import CoreGraphics

/// Moves the real macOS cursor. Needs Accessibility permission. Thread-safe.
struct CursorController: Sendable {
    func move(to point: CGPoint) {
        let b = ScreenBounds.main
        let p = CGPoint(x: min(max(point.x, b.minX), b.maxX - 1),
                        y: min(max(point.y, b.minY), b.maxY - 1))
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
}
