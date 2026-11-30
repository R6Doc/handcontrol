import CoreGraphics

/// Turns vertical fingertip movement into pixel scroll events. Single-queue use only.
final class ScrollController {
    private var filter = OneEuroFilter(minCutoff: 2.0, beta: 0.01)
    private var lastY: Double?
    private var remainder = 0.0

    /// `y` is the fingers' position in screen pixels. Content follows the fingers
    /// (like a touchscreen) unless `reverse` is set.
    func update(y: Double, time: Double, speed: Double, reverse: Bool) {
        let filtered = filter.filter(y, at: time)
        defer { lastY = filtered }
        guard let last = lastY else { return }

        let total = (filtered - last) * speed * (reverse ? -1 : 1) + remainder
        let whole = total.rounded(.towardZero)
        remainder = total - whole
        guard whole != 0 else { return }
        CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                wheel1: Int32(whole), wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
    }

    func reset() {
        filter.reset()
        lastY = nil
        remainder = 0
    }
}
