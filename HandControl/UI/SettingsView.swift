import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    private var shortcutOptions: [KeyShortcut?] {
        var options: [KeyShortcut?] = [nil] + KeyShortcut.presets.map { Optional($0) }
        if let current = appState.controlConfig.fistShortcut, !KeyShortcut.presets.contains(current) {
            options.append(current)
        }
        return options
    }

    var body: some View {
        let config = appState.controlConfig

        Form {
            Section("Click & drag") {
                Toggle("Pinch to click, hold to drag", isOn: Binding(
                    get: { config.clickEnabled },
                    set: { on in appState.updateConfig { $0.clickEnabled = on } }))
                Text("Point at a target, then pinch thumb and index finger together. Pinch twice quickly to double-click.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Scroll") {
                Toggle("Two fingers to scroll", isOn: Binding(
                    get: { config.scrollEnabled },
                    set: { on in appState.updateConfig { $0.scrollEnabled = on } }))
                LabeledContent("Speed") {
                    Slider(value: Binding(
                        get: { config.scrollSpeed },
                        set: { v in appState.updateConfig { $0.scrollSpeed = v } }), in: 0.5...4)
                }
                Toggle("Reverse direction", isOn: Binding(
                    get: { config.reverseScroll },
                    set: { on in appState.updateConfig { $0.reverseScroll = on } }))
                Text("Hold up index and middle finger and move them up or down. Content follows your fingers.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Fist") {
                Picker("Shortcut", selection: Binding(
                    get: { config.fistShortcut },
                    set: { value in appState.updateConfig { $0.fistShortcut = value } })) {
                    ForEach(shortcutOptions, id: \.self) { option in
                        Text(option?.label ?? "None").tag(option)
                    }
                }
                HStack {
                    Button(appState.isRecordingShortcut ? "Press a key combination…" : "Record custom shortcut…") {
                        appState.beginRecordingShortcut()
                    }
                    .disabled(appState.isRecordingShortcut)
                    if appState.isRecordingShortcut {
                        Button("Cancel") { appState.stopRecording() }
                    }
                }
                Text("Hold a fist for half a second. Open your hand to re-arm it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}
