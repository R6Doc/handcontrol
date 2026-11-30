import CoreGraphics

/// Switches Spaces by sending the standard "Move left/right a space" shortcut (Ctrl+←/→).
/// Requires Accessibility, and that shortcut enabled in
/// System Settings -> Keyboard -> Keyboard Shortcuts -> Mission Control (on by default).
struct DesktopSwitcher: Sendable {
    func switchDesktop(_ direction: SwipeDirection) {
        KeyboardController().press(keyCode: direction == .left ? 123 : 124, flags: .maskControl)
    }
}
