struct GestureConfig: Sendable {
    /// A finger counts as extended when its tip is this many times farther from the
    /// wrist than its PIP joint.
    var extensionRatio = 1.15
    /// Fist: every fingertip is within this many palm-lengths of the wrist.
    var fistTipRatio = 1.1
    /// Frames a pose must persist before it's trusted (filters flicker between poses).
    var poseStableFrames = 2

    // Pinch distances are thumb-tip to index-tip, in palm lengths (wrist -> middle knuckle).
    var pinchOn = 0.30         // closes below this  -> mouse down
    var pinchOff = 0.50        // opens above this   -> mouse up (hysteresis)
    var pinchFreeze = 0.75     // cursor stops following the fingertip while the pinch closes
    var pinchArmWindow = 0.5   // a pinch only counts if the hand was pointing this recently (s)
    var dragDeadzone = 14.0    // pixels a held pinch must move before it becomes a drag
    var lostGrace = 0.3        // seconds of lost tracking before a held button is released

    var fistHold = 0.5         // seconds a fist must be held to fire its shortcut

    /// Swipe distances are measured in palm lengths (wrist -> middle knuckle), so a swipe
    /// works the same anywhere in the frame and at any distance from the camera.
    var swipeWindow = 0.4
    var swipeMinDistance = 1.3         // palm lengths travelled
    var swipeMinSpeed = 4.0            // palm lengths per second
    var swipeMaxVerticalRatio = 0.6
    /// Ignores the hand's return stroke after a swipe.
    var swipeCooldown = 0.9

    static let `default` = GestureConfig()
}
