import AppKit
import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black

                CameraPreview(session: appState.camera.session, status: appState.status)
                TrackingOverlay()

                switch appState.status {
                case .running:
                    VStack {
                        HStack(alignment: .top) {
                            StatsHUD()
                            Spacer()
                            if appState.controlConfig.isEnabled { ControllingBadge() }
                        }
                        Spacer()
                    }
                    .padding(12)
                case .starting:
                    ProgressView("Starting camera…").colorScheme(.dark)
                case .idle:
                    Button("Start Camera") { Task { await appState.start() } }
                case .permissionDenied:
                    MessageView(title: "Camera access needed",
                                message: "Allow HandControl in System Settings → Privacy & Security → Camera.",
                                actionTitle: "Open Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                case .failed(let message):
                    MessageView(title: "Camera error", message: message, actionTitle: "Retry") {
                        Task { await appState.start() }
                    }
                }

                if let banner = appState.banner {
                    Text(banner)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(.black.opacity(0.7), in: Capsule())
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: appState.banner)

            ControlBar()
        }
        .task { await appState.start() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            appState.refreshAccessibility()
        }
    }
}

private struct ControllingBadge: View {
    @Environment(AppState.self) private var appState

    private var badgeText: String {
        let status = appState.controlStatus
        if status.pinching { return "PINCH • CLICK / DRAG" }
        if status.scrolling { return "SCROLLING" }
        if status.cursorActive { return "CONTROLLING CURSOR" }
        return "CONTROL ON"
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(.red).frame(width: 9, height: 9)
            Text(badgeText)
                .font(.system(.caption, design: .monospaced).weight(.bold))
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.black.opacity(0.65), in: Capsule())
        .foregroundStyle(.white)
    }
}

private struct StatsHUD: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let stats = appState.stats
        VStack(alignment: .leading, spacing: 4) {
            Label(stats.handCount == 0 ? "No hands" : stats.handCount == 1 ? "1 hand" : "\(stats.handCount) hands",
                  systemImage: stats.handCount > 0 ? "hand.raised.fill" : "hand.raised.slash")
                .foregroundStyle(stats.handCount > 0 ? .green : .secondary)
            row("Pose", poseName)
            row("Confidence", stats.handCount > 0 ? String(format: "%.0f%%", stats.confidence * 100) : "–")
            row("FPS", String(format: "%.1f", stats.fps))
            row("Latency", String(format: "%.0f ms", stats.latencyMs))
            row("Vision", String(format: "%.1f ms", stats.processingMs))
        }
        .font(.system(.callout, design: .monospaced))
        .padding(10)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
    }

    private var poseName: String {
        switch appState.controlStatus.pose {
        case .pointing: appState.controlStatus.pinching ? "Pinching" : "Pointing"
        case .twoFingers: "Two fingers"
        case .fist: "Fist"
        case .openPalm: "Open palm"
        case .other: "Other"
        case nil: "–"
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(.white.opacity(0.7))
            Spacer(minLength: 16)
            Text(value)
        }
        .frame(width: 190)
    }
}

private struct MessageView: View {
    let title: String
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(title).font(.headline)
            Text(message).font(.callout).multilineTextAlignment(.center)
            Button(actionTitle, action: action)
        }
        .padding(24)
        .frame(maxWidth: 380)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
