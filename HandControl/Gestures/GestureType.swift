enum HandPose: Sendable, Equatable {
    case pointing    // index out, others curled     -> moves the cursor (pinch from here = click / drag)
    case twoFingers  // index + middle out           -> scroll
    case fist        // all four fingers tucked in   -> configurable shortcut
    case openPalm    // all four fingers extended    -> desktop swipe only
    case other
}

enum SwipeDirection: Sendable, Equatable {
    case left, right
    var opposite: SwipeDirection { self == .left ? .right : .left }
}
