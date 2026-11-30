import Vision

enum Finger: Sendable, CaseIterable {
    case palm, thumb, index, middle, ring, little
}

/// The 21 hand joints. Raw values are stable and independent of Vision,
/// so another tracker (MediaPipe uses the same 21-point layout) can fill them in.
enum HandJoint: Int, CaseIterable, Sendable {
    case wrist
    case thumbCMC, thumbMP, thumbIP, thumbTip
    case indexMCP, indexPIP, indexDIP, indexTip
    case middleMCP, middlePIP, middleDIP, middleTip
    case ringMCP, ringPIP, ringDIP, ringTip
    case littleMCP, littlePIP, littleDIP, littleTip

    var finger: Finger {
        switch self {
        case .wrist: .palm
        case .thumbCMC, .thumbMP, .thumbIP, .thumbTip: .thumb
        case .indexMCP, .indexPIP, .indexDIP, .indexTip: .index
        case .middleMCP, .middlePIP, .middleDIP, .middleTip: .middle
        case .ringMCP, .ringPIP, .ringDIP, .ringTip: .ring
        case .littleMCP, .littlePIP, .littleDIP, .littleTip: .little
        }
    }

    var visionName: VNHumanHandPoseObservation.JointName {
        switch self {
        case .wrist: .wrist
        case .thumbCMC: .thumbCMC
        case .thumbMP: .thumbMP
        case .thumbIP: .thumbIP
        case .thumbTip: .thumbTip
        case .indexMCP: .indexMCP
        case .indexPIP: .indexPIP
        case .indexDIP: .indexDIP
        case .indexTip: .indexTip
        case .middleMCP: .middleMCP
        case .middlePIP: .middlePIP
        case .middleDIP: .middleDIP
        case .middleTip: .middleTip
        case .ringMCP: .ringMCP
        case .ringPIP: .ringPIP
        case .ringDIP: .ringDIP
        case .ringTip: .ringTip
        case .littleMCP: .littleMCP
        case .littlePIP: .littlePIP
        case .littleDIP: .littleDIP
        case .littleTip: .littleTip
        }
    }
}

struct Landmark: Sendable {
    /// Normalized image coordinates, origin at the bottom-left (Vision convention).
    var x: Double
    var y: Double
    var confidence: Float
}

enum HandSide: String, Sendable, Codable { case left, right, unknown }

struct HandLandmarks: Sendable {
    let points: [HandJoint: Landmark]
    /// As reported by the detector, in camera-image terms (not mirrored).
    let side: HandSide

    /// Mean joint confidence, 0...1.
    var confidence: Float {
        points.isEmpty ? 0 : points.values.reduce(0) { $0 + $1.confidence } / Float(points.count)
    }

    subscript(joint: HandJoint) -> Landmark? { points[joint] }

    /// Skeleton connections for drawing.
    static let bones: [(HandJoint, HandJoint)] = {
        let chains: [[HandJoint]] = [
            [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip],
            [.wrist, .indexMCP, .indexPIP, .indexDIP, .indexTip],
            [.middleMCP, .middlePIP, .middleDIP, .middleTip],
            [.ringMCP, .ringPIP, .ringDIP, .ringTip],
            [.wrist, .littleMCP, .littlePIP, .littleDIP, .littleTip],
            [.indexMCP, .middleMCP, .ringMCP, .littleMCP], // knuckle row
        ]
        return chains.flatMap { chain in zip(chain, chain.dropFirst()).map { ($0, $1) } }
    }()
}
