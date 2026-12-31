# Head Goal

A header-into-goal game controlled entirely by your head, using AirPods motion sensors (`CMHeadphoneMotionManager`).

## How to play
Crosses fly in from the sides toward the green ring. **Turn your head** to move the aim marker along the goal line, then **nod** while the ball is inside the ring (the ring turns solid green) to head it at the goal.
- Corner shots (near a post) score 2, other goals 1.
- A save, a wide shot, a late ball: each costs a life. Three lives.
- Turning right aims right. If it feels reversed on your device, use *Invert aiming* on the menu.
- Position at kick-off (and after resuming) is calibrated as "straight at the goal".

## Architecture (MVVM)
- `Models/` – `GameConfig`, `GameSnapshot`, `Outcome`, `HeadPose`, `HeadGesture`
- `Services/` – `GameEngine` (pure rules, deterministic, no UI or sensors), `HeadMotionService` (Core Motion behind a protocol), `GestureDetector` (nod recognition), `DisplayLinkDriver` (`CADisplayLink` frame loop)
- `ViewModels/` – `MotionViewModel` (sensor stream, calibration, diagnostics), `GameViewModel` (head yaw → aim, nod → header, screen flow, pause on background or lost headphones)
- `Views/` – SwiftUI `Canvas` renderer and overlays

## Requirements
Physical iPhone + AirPods Pro / Max / 3rd gen or newer, set as the active audio output. Motion data isn't available in the Simulator. Allow Motion & Fitness access when asked.

## Build
```bash
xcodegen generate && open HeadGoal.xcodeproj
```

## Apple documentation
- [CMHeadphoneMotionManager](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager)
- [CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink)
- [Canvas](https://developer.apple.com/documentation/swiftui/canvas)
