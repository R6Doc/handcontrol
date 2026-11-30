import CoreGraphics

enum ScreenBounds {
    /// Main display in global Core Graphics coordinates (origin top-left, points).
    /// Multi-display support comes later.
    static var main: CGRect { CGDisplayBounds(CGMainDisplayID()) }
}
