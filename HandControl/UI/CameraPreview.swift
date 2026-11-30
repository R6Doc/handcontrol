import AVFoundation
import SwiftUI

/// The preview and the overlay must agree on mirroring.
enum PreviewGeometry {
    static let mirrored = true
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    /// Passed only so SwiftUI calls `updateNSView` once the session is running
    /// (the layer's connection doesn't exist before then).
    let status: AppState.Status

    func makeNSView(context: Context) -> PreviewNSView {
        let view = PreviewNSView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspect
        return view
    }

    func updateNSView(_ view: PreviewNSView, context: Context) {
        view.applyMirroring()
    }

    final class PreviewNSView: NSView {
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
        }

        required init?(coder: NSCoder) { fatalError("not supported") }

        override func makeBackingLayer() -> CALayer { AVCaptureVideoPreviewLayer() }

        override func layout() {
            super.layout()
            applyMirroring()
        }

        func applyMirroring() {
            guard let connection = previewLayer.connection, connection.isVideoMirroringSupported else { return }
            connection.automaticallyAdjustsVideoMirroring = false
            if connection.isVideoMirrored != PreviewGeometry.mirrored {
                connection.isVideoMirrored = PreviewGeometry.mirrored
            }
        }
    }
}
