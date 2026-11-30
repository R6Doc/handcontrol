import CoreGraphics
import os

/// Left button: press / drag / release, with double- and triple-click counting.
/// State is lock-protected so a held button can be released from any thread
/// (emergency stop, disabling control, app quit).
final class MouseController: Sendable {
    private struct State {
        var isDown = false
        var clickCount = 0
        var lastUp = -Double.infinity
        var lastUpPosition = CGPoint.zero
    }
    private let state = OSAllocatedUnfairLock(initialState: State())
    private static let doubleClickInterval = 0.4

    func press(at point: CGPoint, time: Double) {
        state.withLock { s in
            let near = hypot(point.x - s.lastUpPosition.x, point.y - s.lastUpPosition.y) < 12
            s.clickCount = (time - s.lastUp < Self.doubleClickInterval && near) ? min(s.clickCount + 1, 3) : 1
            s.isDown = true
            Self.post(.leftMouseDown, point, s.clickCount)
        }
    }

    func drag(to point: CGPoint) {
        state.withLock { s in
            guard s.isDown else { return }
            Self.post(.leftMouseDragged, point, s.clickCount)
        }
    }

    func release(at point: CGPoint, time: Double) {
        state.withLock { s in
            guard s.isDown else { return }
            Self.post(.leftMouseUp, point, s.clickCount)
            s.isDown = false
            s.lastUp = time
            s.lastUpPosition = point
        }
    }

    /// Safety net: lifts the button wherever the cursor currently is.
    func releaseNow() {
        release(at: CGEvent(source: nil)?.location ?? .zero, time: CameraFrame.now())
    }

    private static func post(_ type: CGEventType, _ point: CGPoint, _ clickCount: Int) {
        let b = ScreenBounds.main
        let p = CGPoint(x: min(max(point.x, b.minX), b.maxX - 1), y: min(max(point.y, b.minY), b.maxY - 1))
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .left) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
        event.post(tap: .cghidEventTap)
    }
}
