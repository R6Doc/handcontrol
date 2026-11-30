import CoreGraphics

/// Posts key presses. Needs Accessibility permission. Thread-safe.
struct KeyboardController: Sendable {
    func press(_ shortcut: KeyShortcut) {
        press(keyCode: CGKeyCode(shortcut.keyCode), flags: CGEventFlags(rawValue: shortcut.flags))
    }

    func press(keyCode: CGKeyCode, flags: CGEventFlags) {
        var flags = flags
        // Real arrow-key presses carry the fn flag; Spaces/Mission Control shortcuts expect it.
        if (123...126).contains(keyCode) { flags.insert(.maskSecondaryFn) }
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}
