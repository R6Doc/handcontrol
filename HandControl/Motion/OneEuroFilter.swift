import Foundation

/// One Euro filter (Casiez et al.): heavy smoothing when moving slowly (kills jitter),
/// light smoothing when moving fast (keeps latency low). Uses real timestamps.
struct OneEuroFilter {
    var minCutoff: Double
    var beta: Double
    var dCutoff: Double

    private var prevRaw: Double?
    private var prevFiltered = 0.0
    private var prevDerivative = 0.0
    private var prevTime = 0.0

    init(minCutoff: Double = 1.5, beta: Double = 0.02, dCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.dCutoff = dCutoff
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1 / (2 * Double.pi * cutoff)
        return 1 / (1 + tau / dt)
    }

    mutating func filter(_ value: Double, at time: Double) -> Double {
        guard let raw = prevRaw, time > prevTime else {
            prevRaw = value; prevFiltered = value; prevDerivative = 0; prevTime = time
            return value
        }
        let dt = time - prevTime
        let derivative = (value - raw) / dt
        let ad = Self.alpha(cutoff: dCutoff, dt: dt)
        let dHat = ad * derivative + (1 - ad) * prevDerivative
        let a = Self.alpha(cutoff: minCutoff + beta * abs(dHat), dt: dt)
        let filtered = a * value + (1 - a) * prevFiltered

        prevRaw = value; prevFiltered = filtered; prevDerivative = dHat; prevTime = time
        return filtered
    }

    mutating func reset() { prevRaw = nil }
}
