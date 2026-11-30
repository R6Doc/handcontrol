import AppKit

/// A keyboard shortcut the fist gesture can fire. Codable so it persists in settings.
struct KeyShortcut: Codable, Sendable, Equatable, Hashable {
    var keyCode: UInt16
    var flags: UInt64      // CGEventFlags raw value
    var label: String

    static let missionControl = KeyShortcut(keyCode: 126, flags: CGEventFlags.maskControl.rawValue, label: "Mission Control (⌃↑)")
    static let appExpose = KeyShortcut(keyCode: 125, flags: CGEventFlags.maskControl.rawValue, label: "App Exposé (⌃↓)")
    static let spotlight = KeyShortcut(keyCode: 49, flags: CGEventFlags.maskCommand.rawValue, label: "Spotlight (⌘Space)")
    static let screenshot = KeyShortcut(keyCode: 21, flags: (CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue), label: "Screenshot (⇧⌘4)")
    static let lockScreen = KeyShortcut(keyCode: 12, flags: (CGEventFlags.maskCommand.rawValue | CGEventFlags.maskControl.rawValue), label: "Lock Screen (⌃⌘Q)")

    static let presets: [KeyShortcut] = [.missionControl, .appExpose, .spotlight, .screenshot, .lockScreen]

    /// Builds a shortcut from a recorded key press.
    static func recorded(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) -> KeyShortcut {
        var flags: CGEventFlags = []
        var symbols = ""
        if modifiers.contains(.control) { flags.insert(.maskControl); symbols += "⌃" }
        if modifiers.contains(.option) { flags.insert(.maskAlternate); symbols += "⌥" }
        if modifiers.contains(.shift) { flags.insert(.maskShift); symbols += "⇧" }
        if modifiers.contains(.command) { flags.insert(.maskCommand); symbols += "⌘" }
        return KeyShortcut(keyCode: keyCode, flags: flags.rawValue,
                           label: symbols + keyName(keyCode: keyCode, characters: characters))
    }

    private static func keyName(keyCode: UInt16, characters: String?) -> String {
        let special: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        ]
        return special[keyCode] ?? (characters?.uppercased() ?? "Key \(keyCode)")
    }
}
