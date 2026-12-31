import Combine
import Foundation

enum GameScreen: Equatable {
    case home, cup, settings
    case briefing(Int)
    case tutorial
    case tutorialDone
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
    @Published private(set) var hint: String?
    @Published var invertAim: Bool { didSet { store.save(invertAim, key: Keys.invert) } }
    @Published var soundOn: Bool { didSet { store.save(soundOn, key: Keys.sound); sound.isEnabled = soundOn } }

    let scene = SceneState()

    private enum Keys {
        static let invert = "headgoal.invertAim"
        static let sound = "headgoal.sound"
        static let progress = "headgoal.progress"
    }
    /// Head turn (radians) that reaches the post: about 20°.
    private let yawToPost = 0.35

    private let motion: MotionViewModel
    private let store: PersistenceStore
    private let engine = GameEngine()
    private let sound = SoundService()
    private let driver = DisplayLinkDriver()
    private var bag = Set<AnyCancellable>()
    private var countdownTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var screenBeforePause: GameScreen = .home
    private var lastPose: HeadPose?
    private var isSteady = false

    init(motion: MotionViewModel, store: PersistenceStore = .shared) {
        self.motion = motion
        self.store = store
        invertAim = store.load(Keys.invert, default: false)
        soundOn = store.load(Keys.sound, default: true)
        progress = store.load(Keys.progress, default: PlayerProgress())
        sound.isEnabled = soundOn

        motion.poseStream.sink { [weak self] in self?.received($0) }.store(in: &bag)
        motion.nodStream.sink { [weak self] in self?.nodded(yaw: $0) }.store(in: &bag)
        motion.$state.removeDuplicates().sink { [weak self] state in
            if state != .streaming { self?.pause() }
        }.store(in: &bag)
        driver.onFrame = { [weak self] in self?.frame($0) }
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

    func showHome() { countdownTask?.cancel(); screen = .home }
    func showCup() { screen = .cup }
    func showSettings() { screen = .settings }
    func brief(_ index: Int) { round = Round.cup[index]; screen = .briefing(index) }

    func play() {
        if progress.tutorialDone { showCup() } else { startTutorial() }
    }

    func startTutorial() {
        coach = TutorialCoach()
        mode = .practice
        round = .practice
        engine.start(.practice)
        scene.snapshot = engine.snapshot
        motion.calibrate()
        screen = .tutorial
    }

    func start(_ mode: GameMode) {
        self.mode = mode
        engine.start(mode)
        round = engine.round
        scene.snapshot = engine.snapshot
        runCountdown()
    }

    func replay() { start(mode) }

    func pause() {
        switch screen {
        case .tutorial: screenBeforePause = .tutorial
        case .playing, .countdown: screenBeforePause = .playing
        default: return
        }
        countdownTask?.cancel()
        screen = .paused
    }

    func resume() {
        guard screen == .paused, motion.state == .streaming else { return }
        if screenBeforePause == .tutorial { screen = .tutorial } else { runCountdown() }
    }

    func recentre() {
        motion.calibrate()
        FeedbackService.shared.tap()
        show(hint: "Centred. Keep facing the screen.")
    }

    // MARK: Loop

    private func runCountdown() {
        countdownTask?.cancel()
        countdownTask = Task { [weak self] in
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
    }

    private func handle(_ event: GameEvent) {
        switch event {
        case .launched: break
        case .beat(let isContact): sound.play(isContact ? .contact : .tick)
        case .resolved(let result):
            if result.kind == .goal {
                sound.play(.cheer)
                FeedbackService.shared.success()
            } else {
                sound.play(.groan)
                FeedbackService.shared.warning()
            }
        case .finished(let won): finish(won: won)
        }
    }

    private func finish(won: Bool) {
        let s = engine.snapshot
        sound.play(.whistle)
        switch mode {
        case .practice:
            progress.tutorialDone = true
            store.save(progress, key: Keys.progress)
            screen = .tutorialDone
            return
        case .cup(let index):
            let stars = won ? max(1, s.lives) : 0
            let isBest = stars > (progress.stars[index] ?? 0)
            if isBest { progress.stars[index] = stars }
            screen = .result(MatchResult(mode: mode, won: won, score: s.score, goals: s.goals, stars: stars,
                                         bestStreak: s.bestStreak, isNewBest: isBest))
        case .survival:
            let isBest = s.score > progress.survivalBest
            if isBest { progress.survivalBest = s.score }
            screen = .result(MatchResult(mode: mode, won: false, score: s.score, goals: s.goals, stars: 0,
                                         bestStreak: s.bestStreak, isNewBest: isBest))
        }
        store.save(progress, key: Keys.progress)
    }

    // MARK: Head input

    private func received(_ pose: HeadPose) {
        if let last = lastPose {
            isSteady = abs(HeadPose.wrap(pose.yaw - last.yaw)) + abs(pose.pitch - last.pitch) < 0.02
        }
        lastPose = pose
    }

    private func nodded(yaw: Double) {
        scene.nod = 1
        switch screen {
        case .tutorial where coach.step == .practice: head(yaw)
        case .tutorial:
            guard coach.step == .nod else { return }
            sound.play(.header)
            FeedbackService.shared.header()
            if let done = coach.nodded() { completed(done) }
        case .playing: head(yaw)
        default: break
        }
    }

    private func head(_ yaw: Double) {
        // Use where the player was looking just before the nod, which itself wobbles the head.
        switch engine.header(aim: aim(fromYaw: yaw)) {
        case .struck:
            sound.play(.header)
            FeedbackService.shared.header()
            hint = nil
        case .tooEarly: show(hint: "Too early. Wait for the rings to meet.")
        case .noBall: break
        }
    }

    private func completed(_ step: TutorialCoach.Step) {
        FeedbackService.shared.success()
        sound.play(.contact)
        switch step {
        case .centre: motion.calibrate()
        // Core Motion yaw should grow to the left; if it didn't, flip the aim for this device.
        case .right: invertAim = coach.leftSign < 0
        default: break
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
