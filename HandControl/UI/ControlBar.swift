import SwiftUI

struct ControlBar: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let config = appState.controlConfig

        VStack(spacing: 8) {
            if !appState.accessibilityGranted {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                    Text("Accessibility permission is required to move the cursor and switch desktops.")
                    Spacer()
                    Button("Grant Access…") { appState.requestAccessibility() }
                }
                .font(.callout)
            }

            HStack(spacing: 20) {
                Toggle("Control Mac", isOn: Binding(
                    get: { config.isEnabled },
                    set: { appState.setControlEnabled($0) }))
                    .toggleStyle(.switch)
                    .tint(.red)

                Picker("Hand", selection: Binding(
                    get: { config.controlSide },
                    set: { side in appState.updateConfig { $0.controlSide = side } })) {
                    Text("Right").tag(HandSide.right)
                    Text("Left").tag(HandSide.left)
                }
                .pickerStyle(.segmented)
                .fixedSize()

                Toggle("Swipe to switch desktops", isOn: Binding(
                    get: { config.swipeEnabled },
                    set: { on in appState.updateConfig { $0.swipeEnabled = on } }))

                Toggle("Reverse", isOn: Binding(
                    get: { config.reverseSwipe },
                    set: { on in appState.updateConfig { $0.reverseSwipe = on } }))
                    .disabled(!config.swipeEnabled)

                Spacer()
                SettingsLink { Image(systemName: "gearshape") }
                    .help("Gesture settings")
            }

            HStack {
                Text("☝ move   🤏 click / hold to drag   ✌ scroll   ✊ shortcut   🖐 sweep sideways: switch desktop")
                Spacer()
                Text("Emergency stop: ⌃⌥⎋")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.bar)
    }
}
