# Head Goal

A football header game you play with your head. AirPods motion sensors (`CMHeadphoneMotionManager`) turn real head movement into aiming and heading.

## How to play
- **Turn your head** to aim. The marker in the goal is green when the shot is open, red when it is covered or wide.
- **Nod** when the closing ring meets the inner ring. Perfect timing gives the keeper less time to dive and clears defenders.
- A save, block, wide shot or missed ball costs one of three lives. Goals in a row multiply the score up to ×4.

The interactive tutorial teaches each movement and waits until you have done it. It also detects whether left and right are reversed on your device.

## Modes
- **The Cup**: eight rounds, each adding one rule (patrolling keeper, gold stars, defenders, wind, a long-diving keeper). Lives kept become stars.
- **Survival**: endless crosses that get faster and harder.

## Architecture (MVVM)
- `Models/`: rounds, rules, results and saved progress
- `Services/`: `GameEngine` (pure rules), `HeaderDetector` (recognises a nod as it starts), `TutorialCoach`, `HeadMotionService` (Core Motion behind a protocol), `SoundService` (synthesised effects and timing count-in)
- `ViewModels/`: `MotionViewModel` (connection, reconnects, calibration), `GameViewModel` (screen flow, head input to game)
- `Views/`: SwiftUI `Canvas` stadium and action layers, HUD, tutorial and menus

## Requirements
An iPhone on iOS 16.2+ and AirPods with head tracking (AirPods Pro, AirPods Max, or AirPods 3 or later). The AirPods must be connected to the iPhone, not to a Mac or iPad; the app tells you when they aren't. Head motion isn't available in the Simulator.

## Build
Set your signing team in Xcode after generating.
```bash
xcodegen generate && open HeadGoal.xcodeproj
```

## Apple documentation
- [CMHeadphoneMotionManager](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager)
- [Canvas](https://developer.apple.com/documentation/swiftui/canvas)
- [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine)
- [CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink)
