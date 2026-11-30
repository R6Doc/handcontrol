import CoreGraphics
import Foundation
import os

struct ControlConfig: Sendable, Equatable, Codable {
    /// Master switch. Off by default and never persisted; nothing touches the Mac while off.
    var isEnabled = false
    var controlSide: HandSide = .right
    var swipeEnabled = true
    var reverseSwipe = false
    var clickEnabled = true
    var scrollEnabled = true
    var scrollSpeed = 1.5
    var reverseScroll = false
    /// Fired by holding a fist. nil = fist does nothing.
    var fistShortcut: KeyShortcut? = .missionControl
}

/// Something worth telling the user about (desktop switched, shortcut fired).
struct ControlEvent: Sendable, Equatable {
    let id: Int
    let text: String
}

struct ControlStatus: Sendable, Equatable {
    var pose: HandPose?          // debounced pose of the control hand
    var cursorActive = false
    var pinching = false
    var scrolling = false
    /// Most recent event; the id lets the UI notice new ones even if it skips frames.
    var event: ControlEvent?
}

/// Tracking result + what the control layer did with it. One value per frame.
struct FrameUpdate: Sendable {
    let tracking: HandTrackingResult
    let control: ControlStatus
}

/// Camera frame -> cursor / click / scroll / shortcut / desktop events, entirely on the
/// camera queue, independent of SwiftUI. Knows nothing about Vision.
final class ControlPipeline: @unchecked Sendable {
    private let configLock = OSAllocatedUnfairLock(initialState: ControlConfig())

    private let gc = GestureConfig.default
    private let classifier = HandPoseClassifier()
    private let mapper = CoordinateMapper()
    private let motion = MotionController()
    private let cursor = CursorController()
    private let mouse = MouseController()
    private let scroll = ScrollController()
    private let keyboard = KeyboardController()
    private let desktop = DesktopSwitcher()

    // Camera queue only.
    private var swipe = SwipeRecognizer()
    private var eventID = 0
    private var lastEvent: ControlEvent?

    private var candidatePose: HandPose?
    private var candidateFrames = 0
    private var stablePose: HandPose?

    private var lastPointingTime = -Double.infinity
    private var lastSeenTime = -Double.infinity
    private var pinching = false
    private var dragStarted = false
    private var pinchOffset = CGVector.zero
    private var downPosition = CGPoint.zero
    private var cursorPosition: CGPoint?

    private var fistSince: Double?
    private var fistFired = false

    /// Callable from any thread.
    func setConfig(_ config: ControlConfig) {
        configLock.withLock { $0 = config }
        // Never leave the button stuck down if control is switched off mid-drag.
        if !config.isEnabled { mouse.releaseNow() }
    }

    func process(_ result: HandTrackingResult) -> ControlStatus {
        let config = configLock.withLock { $0 }
        let now = result.captureTime
        let size = result.imageSize
        let bounds = ScreenBounds.main

        let shapes = result.hands.map { classifier.analyze($0, imageSize: size) }
        let controlIndex = result.hands.firstIndex { $0.side == config.controlSide }
        let rawPose = controlIndex.map { shapes[$0].pose }
        let pose = debounce(rawPose)

        guard config.isEnabled else {
            releaseAll()
            return ControlStatus(pose: pose, event: lastEvent)
        }

        var status = ControlStatus(pose: pose, event: lastEvent)

        if let i = controlIndex {
            let hand = result.hands[i]
            let shape = shapes[i]
            lastSeenTime = now
            if rawPose == .pointing { lastPointingTime = now }

            // MARK: Pinch (click / drag)
            var frozen = false
            if !config.clickEnabled {
                if pinching { endPinch(now) }
            } else if let ratio = shape.pinchRatio {
                let armed = now - lastPointingTime < gc.pinchArmWindow
                let pinchable = rawPose != .fist && rawPose != .openPalm && rawPose != .twoFingers
                if pinching {
                    if ratio > gc.pinchOff { endPinch(now) }
                } else if armed && pinchable {
                    if ratio < gc.pinchOn {
                        beginPinch(hand, now)
                    } else if ratio < gc.pinchFreeze {
                        frozen = true   // fingers closing: don't let the cursor slide off the target
                    }
                }
            }

            // MARK: Cursor
            if pinching {
                if let mid = pinchPoint(hand) {
                    let target = offset(mapper.screenPoint(for: mid, in: bounds), pinchOffset)
                    let smoothed = motion.smooth(target, at: now)
                    if !dragStarted, hypot(smoothed.x - downPosition.x, smoothed.y - downPosition.y) > gc.dragDeadzone {
                        dragStarted = true
                    }
                    if dragStarted {
                        mouse.drag(to: smoothed)
                        cursorPosition = smoothed
                    }
                }
                status.cursorActive = true
            } else if pose == .pointing, !frozen, let tip = hand[.indexTip] {
                let smoothed = motion.smooth(mapper.screenPoint(for: tip, in: bounds), at: now)
                cursor.move(to: smoothed)
                cursorPosition = smoothed
                status.cursorActive = true
            } else {
                motion.reset()
            }

            // MARK: Scroll
            if config.scrollEnabled, !pinching, pose == .twoFingers,
               let a = hand[.indexTip], let b = hand[.middleTip] {
                let mid = Landmark(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, confidence: min(a.confidence, b.confidence))
                let p = mapper.screenPoint(for: mid, in: bounds)
                scroll.update(y: p.y, time: now, speed: config.scrollSpeed, reverse: config.reverseScroll)
                status.scrolling = true
            } else {
                scroll.reset()
            }
        } else {
            scroll.reset()
            if pinching {
                // Brief tracking dropouts mid-drag are tolerated; a real loss releases the button.
                if now - lastSeenTime > gc.lostGrace { endPinch(now) }
            } else {
                motion.reset()
            }
        }

        // MARK: Fist -> shortcut (either hand, held)
        if !pinching, shapes.contains(where: { $0.pose == .fist }) {
            if fistSince == nil { fistSince = now }
            if !fistFired, let since = fistSince, now - since >= gc.fistHold, let shortcut = config.fistShortcut {
                keyboard.press(shortcut)
                fistFired = true
                emit("✊  \(shortcut.label)")
            }
        } else {
            fistSince = nil
            fistFired = false
        }

        // MARK: Open-palm sweep -> desktop switch
        if config.swipeEnabled, !pinching {
            if let i = shapes.firstIndex(where: { $0.pose == .openPalm }),
               let direction = swipe.update(hand: result.hands[i], imageSize: size, time: now) {
                let target = config.reverseSwipe ? direction.opposite : direction
                desktop.switchDesktop(target)
                emit(target == .left ? "◀  Desktop left" : "Desktop right  ▶")
            }
        } else {
            swipe.reset()
        }

        status.pinching = pinching
        status.event = lastEvent
        return status
    }

    // MARK: Helpers

    private func beginPinch(_ hand: HandLandmarks, _ now: Double) {
        guard let mid = pinchPoint(hand) else { return }
        let position = CGEvent(source: nil)?.location ?? cursorPosition ?? .zero
        let mapped = mapper.screenPoint(for: mid, in: ScreenBounds.main)
        pinchOffset = CGVector(dx: position.x - mapped.x, dy: position.y - mapped.y)
        downPosition = position
        cursorPosition = position
        dragStarted = false
        pinching = true
        mouse.press(at: position, time: now)
    }

    private func endPinch(_ now: Double) {
        mouse.release(at: dragStarted ? (cursorPosition ?? downPosition) : downPosition, time: now)
        pinching = false
        dragStarted = false
        motion.reset()
    }

    private func releaseAll() {
        if pinching { endPinch(CameraFrame.now()) }
        motion.reset(); scroll.reset(); swipe.reset()
        fistSince = nil; fistFired = false
        cursorPosition = nil
    }

    private func pinchPoint(_ hand: HandLandmarks) -> Landmark? {
        guard let t = hand[.thumbTip], let i = hand[.indexTip] else { return nil }
        return Landmark(x: (t.x + i.x) / 2, y: (t.y + i.y) / 2, confidence: min(t.confidence, i.confidence))
    }

    private func offset(_ p: CGPoint, _ v: CGVector) -> CGPoint { CGPoint(x: p.x + v.dx, y: p.y + v.dy) }

    private func emit(_ text: String) {
        eventID += 1
        lastEvent = ControlEvent(id: eventID, text: text)
    }

    /// A pose must persist for a couple of frames before it's trusted.
    private func debounce(_ raw: HandPose?) -> HandPose? {
        guard let raw else {
            candidatePose = nil; candidateFrames = 0; stablePose = nil
            return nil
        }
        if raw == stablePose {
            candidatePose = nil; candidateFrames = 0
        } else {
            if raw == candidatePose { candidateFrames += 1 } else { candidatePose = raw; candidateFrames = 1 }
            if candidateFrames >= gc.poseStableFrames {
                stablePose = raw; candidatePose = nil; candidateFrames = 0
            }
        }
        return stablePose
    }
}
