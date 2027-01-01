# Head Goal

A football header game you play with your head. AirPods motion sensors (`CMHeadphoneMotionManager`) turn real head movement into aiming and heading.

## How to play
- **Turn your head** to aim. The marker in the goal is green when the shot is open, red when it is covered or wide.
- **Nod** when the closing ring meets the inner ring. Perfect timing gives the keeper less time to dive and clears defenders.
- **Nod harder** for a power shot. It is faster and harder to save, but flies wider. The game compares each nod with your own usual one.
- A save, block, wide shot or missed ball costs one of three lives. Goals in a row multiply the score up to ×4.

The interactive tutorial teaches each movement and waits until you have done it. It also detects whether left and right are reversed on your device.

## Modes
- **The Cup**: eight rounds, each adding one rule (patrolling keeper, gold stars, defenders, wind, a long-diving keeper). Lives kept become stars.
- **Survival**: endless crosses that get faster and harder.
- **Blind Header**: play with your eyes closed. A bell rings from the only gap in the goal and speeds up when you face it, the ball rushes in from its side, and results are spoken.

Sounds are placed in 3D and stay put as you turn your head.

## Play on Apple TV
The `HeadGoalTV` target is the same game for the big screen. tvOS has no Core Motion, so the AirPods stay connected to the iPhone, which sends head movement to the TV.

1. Open Head Goal on the Apple TV and on the iPhone, both on the same Wi-Fi.
2. On the iPhone, tap **Play on Apple TV** and choose your TV. Keep that screen open.
3. Use the TV remote for menus. Play/Pause pauses a match, and the iPhone can pause and re-centre.

Crowd sounds come from the TV. The ball, bell, beeps and spoken results play in the AirPods. Before the first match the game measures how late nods register on your TV and corrects for it; repeat this in Settings if you change TV or picture mode.

The iPhone finds the TV with Bonjour and sends small JSON messages over TCP (`Link/`). Only head movement, AirPods status, the shirt name and the iPhone's name are sent, unencrypted, within the local network. The TV accepts one iPhone at a time.

The iPhone remembers the TV and reconnects with one tap.

The shirt shows your name when your AirPods are named after you, as in "Ryan's AirPods Pro".

## Progress on all your devices
Stars and best scores sync through iCloud key-value storage between devices on the same Apple Account. Devices merge to the best of both, so nothing is lost if you play offline. Aim direction and TV timing stay on each device, because they can differ.

## Architecture (MVVM)
- `Models/`: rounds, rules, results and saved progress
- `Services/`: `GameEngine` (pure rules), `HeaderDetector` (recognises a nod as it starts), `TutorialCoach`, `HeadMotionService` (Core Motion behind a protocol), `SoundService` (synthesised effects, `AVAudioEnvironmentNode` 3D sound, spoken results), `PowerMeter`
- `Link/`: messages and connection between iPhone and Apple TV
- `HeadGoalTV/`: Apple TV app, menus and the iPhone-backed motion and sound services; everything else is shared
- `ViewModels/`: `MotionViewModel` (connection, reconnects, calibration), `GameViewModel` (screen flow, head input to game)
- `Views/`: SwiftUI `Canvas` stadium and action layers, HUD, tutorial and menus

## Requirements
An iPhone on iOS 16.2+ and AirPods with head tracking (AirPods Pro, AirPods Max, or AirPods 3 or later). The AirPods must be connected to the iPhone, not to a Mac or iPad; the app tells you when they aren't. Head motion isn't available in the Simulator.

For the TV version, also an Apple TV on tvOS 17+.

## Build
Set your signing team in Xcode after generating.
```bash
xcodegen generate && open HeadGoal.xcodeproj
```

## Apple documentation
- [CMHeadphoneMotionManager](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager)
- [Canvas](https://developer.apple.com/documentation/swiftui/canvas)
- [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine)
- [AVAudioEnvironmentNode](https://developer.apple.com/documentation/avfaudio/avaudioenvironmentnode)
- [CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink)
