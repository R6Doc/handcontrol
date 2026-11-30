import SwiftUI

/// Draws the 21 landmarks over the preview. Reads `appState.latest` itself so only
/// this view re-renders per frame, not the whole dashboard.
struct TrackingOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let controlSide = appState.controlConfig.controlSide
        Canvas { context, size in
            guard let result = appState.latest, !result.hands.isEmpty,
                  result.imageSize.width > 0, result.imageSize.height > 0 else { return }

            let rect = Self.fittedRect(for: result.imageSize, in: size)

            func position(_ landmark: Landmark) -> CGPoint {
                // Vision: origin bottom-left. Screen: origin top-left. Preview is mirrored.
                let x = PreviewGeometry.mirrored ? 1 - landmark.x : landmark.x
                return CGPoint(x: rect.minX + x * rect.width,
                               y: rect.minY + (1 - landmark.y) * rect.height)
            }

            for landmarks in result.hands {
                var bones = Path()
                for (a, b) in HandLandmarks.bones {
                    guard let pa = landmarks[a], let pb = landmarks[b] else { continue }
                    bones.move(to: position(pa))
                    bones.addLine(to: position(pb))
                }
                context.stroke(bones, with: .color(.white.opacity(0.7)), lineWidth: 2)

                // Which hand Vision thinks this is (and which one drives the cursor).
                if let wrist = landmarks[.wrist] {
                    let name = switch landmarks.side { case .left: "Left"; case .right: "Right"; case .unknown: "?" }
                    let label = landmarks.side == controlSide ? "\(name) • cursor" : name
                    context.draw(Text(label).font(.caption.bold()).foregroundStyle(.white),
                                 at: position(wrist).applying(CGAffineTransform(translationX: 0, y: 18)))
                }

                for joint in HandJoint.allCases {
                    guard let landmark = landmarks[joint] else { continue }
                    let p = position(landmark)
                    let radius: CGFloat = joint == .indexTip ? 7 : 5
                    let dot = Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius,
                                                     width: radius * 2, height: radius * 2))
                    context.fill(dot, with: .color(Self.color(for: joint.finger)))
                    context.stroke(dot, with: .color(.black.opacity(0.5)), lineWidth: 1)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Where an aspect-fit image of `imageSize` lands inside a view of `size`.
    static func fittedRect(for imageSize: CGSize, in size: CGSize) -> CGRect {
        let scale = min(size.width / imageSize.width, size.height / imageSize.height)
        let w = imageSize.width * scale, h = imageSize.height * scale
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }

    static func color(for finger: Finger) -> Color {
        switch finger {
        case .palm: .white
        case .thumb: .orange
        case .index: .green
        case .middle: .cyan
        case .ring: .purple
        case .little: .pink
        }
    }
}
