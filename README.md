# HandControl

**Control your Mac with hand gestures through the webcam.** A native Swift 6 / SwiftUI app that uses Apple's
Vision framework to track your hand and turns gestures into cursor movement, clicks, scrolling and desktop switching.

**Built with:** Swift 6 · SwiftUI · Vision · AVFoundation · CoreGraphics (CGEvent) · XcodeGen

## Gestures

| Gesture | Action |
|---|---|
| ☝️ Point (index finger out) | Move the cursor |
| 🤏 Pinch while pointing | Click · hold to drag · pinch twice to double-click |
| ✌️ Two fingers out | Scroll |
| ✊ Fist (hold ½ s) | Configurable shortcut (e.g. Mission Control) |
| 🖐 Open-palm swipe left / right | Switch desktops |

Left or right hand, reverse scroll and reverse swipe are configurable. A master **Control Mac** switch is off by
default, so nothing moves until you turn it on.

## How it works

```
AVFoundation camera ─► Vision hand pose (21 landmarks, up to 2 hands) ─► pose + gesture recognizer
        ─► One-Euro filter ─► coordinate mapper (active region → screen) ─► CGEvent mouse / scroll / keys
```

- **Scale-invariant gestures:** distances are measured in *palm lengths* (wrist → middle knuckle), so pinches and
  swipes work anywhere in the frame and at any distance from the camera.
- **Stable input:** a pose must persist for a few frames before it's trusted; pinch uses hysteresis (closes at 0.30,
  opens at 0.50 palm lengths) and freezes the cursor while closing so clicks land where you aimed; a drag dead-zone
  separates clicks from drags; a held button is released safely if tracking is lost.
- **Smooth cursor:** the [One-Euro filter](https://gery.casiez.net/1euro/) removes jitter at rest without adding lag
  during fast movement.
- **Swift 6 strict concurrency** throughout, organised by layer: `Camera`, `Tracking`, `Gestures`, `Motion`,
  `Geometry`, `Desktop`, `UI`, `App`.

## Build

Requires macOS 14+ and Xcode 16+. The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
xcodegen generate
open HandControl.xcodeproj    # Run (⌘R)
```

On first launch, allow **Camera** access, then grant **Accessibility** permission (System Settings → Privacy &
Security → Accessibility) so the app can move the cursor. The app isn't sandboxed because Accessibility control
requires it.

## Project layout

| Folder | Responsibility |
|---|---|
| `Camera/` | Capture session and frames |
| `Tracking/` | Vision hand-pose requests and landmark models |
| `Gestures/` | Pose classification, pinch / swipe / fist recognition, tunable thresholds |
| `Motion/` | One-Euro filter and cursor motion |
| `Geometry/` | Camera-to-screen coordinate mapping |
| `Desktop/` | Mouse, scroll, keyboard and desktop-switch events, Accessibility permission |
| `UI/` | Dashboard with camera preview, tracking overlay and settings |

About 1,600 lines of Swift.

## License

MIT
