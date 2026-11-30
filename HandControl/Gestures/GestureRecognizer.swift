import CoreGraphics

struct HandShape: Sendable {
    var pose: HandPose
    /// Thumb-tip to index-tip distance in palm lengths (nil if either joint is missing).
    var pinchRatio: Double?
}

/// Rotation-invariant finger-extension test using distances from the wrist.
struct HandPoseClassifier: Sendable {
    var config: GestureConfig = .default

    func classify(_ hand: HandLandmarks, imageSize: CGSize) -> HandPose {
        analyze(hand, imageSize: imageSize).pose
    }

    func analyze(_ hand: HandLandmarks, imageSize: CGSize) -> HandShape {
        func point(_ joint: HandJoint) -> CGPoint? {
            guard let l = hand[joint] else { return nil }
            // Pixel space, so x and y distances are comparable.
            return CGPoint(x: l.x * imageSize.width, y: l.y * imageSize.height)
        }
        func dist(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

        guard let wrist = point(.wrist), let middleMCP = point(.middleMCP),
              dist(wrist, middleMCP) > 1 else { return HandShape(pose: .other, pinchRatio: nil) }
        let palm = dist(wrist, middleMCP)

        var pinch: Double?
        if let thumb = point(.thumbTip), let index = point(.indexTip) {
            pinch = dist(thumb, index) / palm
        }

        struct Finger { var extended: Bool; var tipRatio: Double }
        func finger(_ pip: HandJoint, _ tip: HandJoint) -> Finger? {
            guard let a = point(pip), let b = point(tip) else { return nil }
            let tipDistance = dist(wrist, b)
            return Finger(extended: tipDistance > dist(wrist, a) * config.extensionRatio,
                          tipRatio: tipDistance / palm)
        }
        guard let index = finger(.indexPIP, .indexTip),
              let middle = finger(.middlePIP, .middleTip),
              let ring = finger(.ringPIP, .ringTip),
              let little = finger(.littlePIP, .littleTip) else {
            return HandShape(pose: .other, pinchRatio: pinch)
        }

        let pose: HandPose
        if index.extended && middle.extended && ring.extended && little.extended {
            pose = .openPalm
        } else if index.extended && !middle.extended && !ring.extended && !little.extended {
            pose = .pointing
        } else if index.extended && middle.extended && !ring.extended && !little.extended {
            pose = .twoFingers
        } else if [index, middle, ring, little].allSatisfy({ $0.tipRatio < config.fistTipRatio }) {
            pose = .fist
        } else {
            pose = .other
        }
        return HandShape(pose: pose, pinchRatio: pinch)
    }
}

/// Detects a fast sideways palm sweep ("slap"). Feed it frames where the palm is open.
/// Position-independent: it only cares how far and how fast the hand travelled, relative
/// to its own size, so it works from anywhere in the frame.
struct SwipeRecognizer {
    private struct Sample { var t: Double; var x: Double; var y: Double; var scale: Double }

    var config: GestureConfig = .default
    private var samples: [Sample] = []
    private var lastTrigger = -Double.infinity

    mutating func reset() { samples.removeAll() }

    /// Direction is from the user's point of view (mirrored preview): hand moving right = `.right`.
    mutating func update(hand: HandLandmarks, imageSize: CGSize, time: Double) -> SwipeDirection? {
        let joints: [HandJoint] = [.wrist, .indexMCP, .middleMCP, .ringMCP, .littleMCP]
        let pts = joints.compactMap { hand[$0] }
        guard pts.count >= 3, imageSize.width > 0 else { return nil }
        let cx = pts.reduce(0) { $0 + $1.x } / Double(pts.count)
        let cy = pts.reduce(0) { $0 + $1.y } / Double(pts.count)

        // Hand size in frame widths (wrist -> middle knuckle).
        var scale = 0.12
        if let w = hand[.wrist], let m = hand[.middleMCP] {
            scale = max(hypot((w.x - m.x) * imageSize.width, (w.y - m.y) * imageSize.height) / imageSize.width, 0.03)
        }

        // Units of frame widths; x mirrored, y flipped to top-left origin.
        let sample = Sample(t: time, x: 1 - cx, y: (1 - cy) * imageSize.height / imageSize.width, scale: scale)
        samples.removeAll { time - $0.t > config.swipeWindow }
        samples.append(sample)

        guard time - lastTrigger > config.swipeCooldown else { return nil }

        // Compare the newest sample with every earlier one in the window, so a swipe that
        // follows a pause isn't diluted by the time spent standing still.
        for first in samples.dropLast() {
            let dt = time - first.t
            guard dt >= 0.06 else { continue }
            let dx = sample.x - first.x
            let dy = sample.y - first.y
            let unit = (sample.scale + first.scale) / 2

            guard abs(dx) >= config.swipeMinDistance * unit,
                  abs(dy) <= config.swipeMaxVerticalRatio * abs(dx),
                  abs(dx) / dt >= config.swipeMinSpeed * unit else { continue }

            lastTrigger = time
            samples.removeAll()
            return dx > 0 ? .right : .left
        }
        return nil
    }
}
