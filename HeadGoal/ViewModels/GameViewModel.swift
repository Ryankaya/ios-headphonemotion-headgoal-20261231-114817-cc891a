import Combine
import Foundation

enum GameScreen: Equatable {
    case home, cup, settings
    case briefing(Int)
    case blindBriefing
    case tutorial
    case tutorialDone
    /// Apple TV only: measuring how late nods register.
    case timing
    /// iPhone only: being the controller for an Apple TV.
    case tv
    case countdown(Int)
    case playing
    case paused
    case result(MatchResult)
}

/// Per-frame state. Kept apart so menus don't re-render at display rate.
@MainActor
final class SceneState: ObservableObject {
    @Published var snapshot = GameSnapshot()
    /// Smoothed aim in goal units.
    @Published var aim = 0.0
    @Published var aimStatus: AimStatus = .open
    /// 1 at the moment of a nod, falling to 0. Animates the on-screen player.
    @Published var nod = 0.0
}

/// Screen flow, and the bridge between head motion and the game rules.
@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var screen: GameScreen = .home
    @Published private(set) var mode: GameMode = .practice
    @Published private(set) var round: Round = .practice
    @Published private(set) var coach = TutorialCoach()
    @Published private(set) var progress: PlayerProgress
    @Published private(set) var timing = TimingSetup()
    @Published private(set) var hint: String?
    @Published var invertAim: Bool {
        didSet {
            guard invertAim != oldValue else { return }
            store.save(invertAim, key: Keys.invert)
            if let data = try? JSONEncoder().encode(invertAim) { cloud?.set(data, Keys.invert) }
        }
    }
    @Published var soundOn: Bool { didSet { store.save(soundOn, key: Keys.sound); updateSound() } }

    let scene = SceneState()

    private enum Keys {
        static let invert = "headgoal.invertAim"
        static let sound = "headgoal.sound"
        static let progress = "headgoal.progress"
        static let power = "headgoal.power"
        static let latency = "headgoal.latency"
    }
    /// Head turn (radians) that reaches the post: about 20°.
    private let yawToPost = 0.35

    private let motion: MotionViewModel
    private let store: PersistenceStore
    private let cloud: CloudStoring?
    private let engine = GameEngine()
    private let sound: GameSound
    /// Set when the picture and sensors are apart, so the delay has to be measured.
    private let measuresTiming: Bool
    private var latency: Double?
    private let driver = DisplayLinkDriver()
    private var bag = Set<AnyCancellable>()
    private var countdownTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var screenBeforePause: GameScreen = .home
    private var screenAfterTiming: GameScreen = .settings
    /// A match waiting for the delay to be measured.
    private var modeAfterTiming: GameMode?
    private var lastPose: HeadPose?
    private var isSteady = false
    private var power: PowerMeter
    private var gapClock = 0.0

    init(motion: MotionViewModel, sound: GameSound, measuresTiming: Bool = false, store: PersistenceStore = .shared,
         cloud: CloudStoring? = nil) {
        self.motion = motion
        self.sound = sound
        self.measuresTiming = measuresTiming
        self.store = store
        self.cloud = cloud
        invertAim = store.load(Keys.invert, default: false)
        soundOn = store.load(Keys.sound, default: true)
        progress = store.load(Keys.progress, default: PlayerProgress())
        power = store.load(Keys.power, default: PowerMeter())
        latency = store.load(Keys.latency, default: nil)
        if measuresTiming, let latency { engine.latency = latency }
        updateSound()

        motion.poseStream.sink { [weak self] in self?.received($0) }.store(in: &bag)
        motion.nodStream.sink { [weak self] in self?.nodded($0) }.store(in: &bag)
        motion.$state.removeDuplicates().sink { [weak self] state in
            if state != .streaming { self?.pause() }
        }.store(in: &bag)
        cloud?.onChange = { [weak self] in self?.mergeCloud() }
        mergeCloud()
        driver.onFrame = { [weak self] in self?.frame($0) }
    }

    // MARK: What to show

    var isInMatch: Bool {
        switch screen {
        case .playing, .countdown, .tutorial, .timing: return true
        default: return false
        }
    }

    var showsAim: Bool {
        switch screen {
        case .playing, .countdown: return true
        case .tutorial: return coach.step != .centre
        default: return false
        }
    }

    var showsOpponents: Bool {
        switch screen {
        case .tutorial: return coach.step == .practice
        case .timing: return false
        default: return true
        }
    }

    // MARK: Lifecycle

    func activate() {
        motion.start()
        motion.reconnectIfNeeded(reason: "app became active")
        driver.start()
    }

    func deactivate() {
        pause()
        driver.stop()
        sound.stop()
    }

    // MARK: Navigation

    func showHome() { countdownTask?.cancel(); sound.stopBall(); screen = .home }
    func showCup() { screen = .cup }
    func showSettings() { screen = .settings }
    func showTV() { screen = .tv }
    func brief(_ index: Int) { round = Round.cup[index]; screen = .briefing(index) }

    func play() {
        if progress.tutorialDone { showCup() } else { startTutorial() }
    }

    func briefBlind() { screen = .blindBriefing }

    func startTutorial() {
        coach = TutorialCoach()
        mode = .practice
        round = .practice
        engine.start(.practice)
        scene.snapshot = engine.snapshot
        motion.calibrate()
        screen = .tutorial
    }

    /// Measures the delay, then returns to where the player was.
    func startTiming(then next: GameScreen = .settings, match: GameMode? = nil) {
        timing = TimingSetup()
        screenAfterTiming = next
        modeAfterTiming = match
        motion.calibrate()
        round = .practice
        screen = .timing
    }

    func cancelTiming() { screen = screenAfterTiming == .settings ? .settings : .home }

    func start(_ mode: GameMode) {
        // Progress from the iPhone can skip the tutorial, which is where the delay is normally measured.
        if measuresTiming, latency == nil { startTiming(then: .home, match: mode); return }
        self.mode = mode
        updateSound()
        // The first ever blind match opens with a ball that waits, explained out loud.
        let guided = mode == .blind && progress.blindBest == nil
        engine.start(mode, guided: guided)
        gapClock = 0
        if guided { sound.say("Close your eyes. Turn your head until the bell rings faster, then nod.") }
        round = engine.round
        scene.snapshot = engine.snapshot
        runCountdown()
    }

    func replay() { start(mode) }

    func pause() {
        switch screen {
        case .tutorial: screenBeforePause = .tutorial
        case .timing: screenBeforePause = .timing
        case .playing, .countdown: screenBeforePause = .playing
        default: return
        }
        countdownTask?.cancel()
        sound.stop()
        if mode == .blind { sound.say("Paused") }
        screen = .paused
    }

    func resume() {
        guard screen == .paused, motion.state == .streaming else { return }
        switch screenBeforePause {
        case .tutorial: screen = .tutorial
        case .timing: startTiming(then: screenAfterTiming, match: modeAfterTiming)
        default: runCountdown()
        }
    }

    func recentre() {
        motion.calibrate()
        FeedbackService.shared.play(.tap)
        show(hint: "Centred. Keep facing the screen.")
    }

    // MARK: Loop

    /// Blind Header can't be played without sound, so it ignores the sound switch.
    private func updateSound() { sound.isEnabled = soundOn || mode == .blind }

    private func runCountdown() {
        countdownTask?.cancel()
        screen = .countdown(3)   // now, so no frame of the previous screen runs over the new match
        let wait = mode == .blind && progress.blindBest == nil ? 4.0 : 0
        countdownTask = Task { [weak self] in
            if wait > 0 {   // let the spoken instructions finish
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                if Task.isCancelled { return }
            }
            for n in stride(from: 3, through: 1, by: -1) {
                self?.screen = .countdown(n)
                self?.sound.play(.tick)
                try? await Task.sleep(nanoseconds: 750_000_000)
                if Task.isCancelled { return }
            }
            guard let self else { return }
            // Whatever the player looks at when play starts is "straight ahead".
            self.motion.calibrate()
            self.sound.play(.whistle)
            self.screen = .playing
        }
    }

    private func frame(_ dt: Double) {
        let target = aim(fromYaw: motion.relativePose.yaw)
        scene.aim += (target - scene.aim) * min(1, dt * 16)
        if scene.nod > 0 { scene.nod = max(0, scene.nod - dt * 2.6) }

        switch screen {
        case .tutorial:
            if coach.step == .practice {
                advanceEngine(dt)
            } else if let done = coach.update(yaw: motion.relativePose.yaw, isSteady: isSteady, dt: dt) {
                completed(done)
            }
        case .timing:
            for isContact in timing.tick(dt) { sound.play(isContact ? .contact : .tick) }
            scene.snapshot = timing.snapshot
        case .playing:
            if scene.snapshot.phase == .idle { motion.absorbDrift(dt) }
            advanceEngine(dt)
        default: break
        }
    }

    private func advanceEngine(_ dt: Double) {
        for event in engine.tick(dt) { handle(event) }
        scene.snapshot = engine.snapshot
        let status = engine.status(aim: scene.aim)
        if scene.aimStatus != status { scene.aimStatus = status }
        updateSpatialSound(dt)
    }

    /// Places sounds in the stadium, not in the player's head: turning towards one brings it to the front.
    private func updateSpatialSound(_ dt: Double) {
        let s = engine.snapshot
        guard s.phase == .crossing else { sound.stopBall(); return }
        let facing = headTurnRight
        let p = s.crossProgress
        sound.moveBall(azimuth: s.side * (1 - p) * .pi / 2 - facing, distance: 1 + 3 * max(0, 1 - p), progress: p)

        guard let halfWidth = engine.round.gapHalfWidth, let gap = s.bonus else { return }
        gapClock -= dt
        guard gapClock <= 0 else { return }
        let isFacing = abs(scene.aim - gap) < halfWidth * 0.75
        // The goal is only 40 degrees wide. Exaggerating the angle makes left and right easy to hear.
        let angle = (gap * yawToPost - facing) * 3
        sound.ringGap(azimuth: min(max(angle, -.pi / 2), .pi / 2), isFacing: isFacing)
        gapClock = isFacing ? 0.21 : 0.42
    }

    /// How far the head is turned to the right, in radians.
    private var headTurnRight: Double { -motion.relativePose.yaw * (invertAim ? -1 : 1) }

    private func handle(_ event: GameEvent) {
        switch event {
        case .launched: break
        case .beat(let isContact): sound.play(isContact ? .contact : .tick)
        case .resolved(let result):
            if result.kind == .goal {
                sound.play(.cheer)
                FeedbackService.shared.play(.success)
            } else {
                sound.play(.groan)
                FeedbackService.shared.play(.warning)
            }
            if mode == .blind { announce(result) }
        case .finished(let won): finish(won: won)
        }
    }

    private func announce(_ r: ShotResult) {
        if r.kind == .goal { sound.say("Goal! \(r.points)"); return }
        let lives = engine.snapshot.lives
        let why = r.kind == .missed ? "Too late. Nod on the third beep." : "\(r.title.capitalized). \(r.advice)."
        sound.say("\(why) \(lives == 1 ? "1 life" : "\(lives) lives") left.")
    }

    private func finish(won: Bool) {
        let s = engine.snapshot
        sound.stopBall()
        sound.play(.whistle)
        store.save(power, key: Keys.power)
        switch mode {
        case .practice:
            progress.tutorialDone = true
            saveProgress()
            screen = .tutorialDone
            return
        case .cup(let index):
            let stars = won ? max(1, s.lives) : 0
            let isBest = stars > (progress.stars[index] ?? 0)
            if isBest { progress.stars[index] = stars }
            screen = .result(MatchResult(mode: mode, won: won, score: s.score, goals: s.goals, stars: stars,
                                         bestStreak: s.bestStreak, isNewBest: isBest))
        case .blind:
            let isBest = s.score > (progress.blindBest ?? 0)
            progress.blindBest = max(s.score, progress.blindBest ?? 0)
            screen = .result(MatchResult(mode: mode, won: false, score: s.score, goals: s.goals, stars: 0,
                                         bestStreak: s.bestStreak, isNewBest: isBest))
            sound.say("Full time. You scored \(s.score)\(isBest ? ", a new best" : ""). You can open your eyes.")
        case .survival:
            let isBest = s.score > progress.survivalBest
            if isBest { progress.survivalBest = s.score }
            screen = .result(MatchResult(mode: mode, won: false, score: s.score, goals: s.goals, stars: 0,
                                         bestStreak: s.bestStreak, isNewBest: isBest))
        }
        saveProgress()
    }

    private func saveProgress() {
        store.save(progress, key: Keys.progress)
        mergeCloud()
    }

    /// Brings this device and iCloud to the same, best, progress.
    private func mergeCloud() {
        guard let cloud else { return }
        func read<T: Decodable>(_ key: String) -> T? { cloud.data(key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
        if let flipped: Bool = read(Keys.invert), flipped != invertAim { invertAim = flipped }
        let theirs: PlayerProgress? = read(Keys.progress)
        let best = theirs.map(progress.merged) ?? progress
        if best != progress {
            progress = best
            store.save(best, key: Keys.progress)
        }
        if best != theirs, best != PlayerProgress(), let data = try? JSONEncoder().encode(best) { cloud.set(data, Keys.progress) }
    }

    // MARK: Head input

    private func received(_ pose: HeadPose) {
        if let last = lastPose {
            isSteady = abs(HeadPose.wrap(pose.yaw - last.yaw)) + abs(pose.pitch - last.pitch) < 0.02
        }
        lastPose = pose
    }

    private func nodded(_ nod: HeaderDetector.Nod) {
        scene.nod = 1
        switch screen {
        case .tutorial where coach.step == .practice: head(nod)
        case .tutorial:
            guard coach.step == .nod else { return }
            sound.play(.header)
            FeedbackService.shared.play(.header)
            power.learn(nod.speed)
            if let done = coach.nodded() { completed(done) }
        case .timing:
            sound.play(.header)
            FeedbackService.shared.play(.header)
            if let measured = timing.nodded(lateness: nod.lateness) { finishTiming(measured) }
        case .playing: head(nod)
        default: break
        }
    }

    private func head(_ nod: HeaderDetector.Nod) {
        let isPower = mode != .practice && power.isPower(nod.speed)
        // Use where the player was looking just before the nod, which itself wobbles the head.
        switch engine.header(aim: aim(fromYaw: nod.yaw), isPower: isPower, lateness: nod.lateness) {
        case .struck:
            sound.play(.header)
            FeedbackService.shared.play(.header)
            hint = nil
        case .tooEarly:
            if mode == .blind { sound.say("Too early") } else { show(hint: "Too early. Wait for the rings to meet.") }
        case .noBall: break
        }
    }

    private func completed(_ step: TutorialCoach.Step) {
        FeedbackService.shared.play(.success)
        sound.play(.contact)
        switch step {
        case .centre: motion.calibrate()
        // Core Motion yaw should grow to the left; if it didn't, flip the aim for this device.
        case .right: invertAim = coach.leftSign < 0
        // The next step is the first one that needs timing.
        case .nod where measuresTiming && latency == nil: startTiming(then: .tutorial)
        default: break
        }
    }

    private func finishTiming(_ measured: Double) {
        latency = measured
        engine.latency = measured
        store.save(measured, key: Keys.latency)
        FeedbackService.shared.play(.success)
        sound.play(.contact)
        scene.snapshot = engine.snapshot
        if let match = modeAfterTiming {
            start(match)
        } else {
            screen = screenAfterTiming
            show(hint: "Timing matched to your TV")
        }
    }

    private func aim(fromYaw yaw: Double) -> Double {
        let raw = -yaw / yawToPost * (invertAim ? -1 : 1)
        return min(max(raw, -GameRules.maxAim), GameRules.maxAim)
    }

    private func show(hint text: String) {
        hint = text
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if !Task.isCancelled { self?.hint = nil }
        }
    }
}
