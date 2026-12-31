import Combine
import Foundation

enum GameScreen: Equatable {
    case menu, countdown(Int), playing, paused, over
}

/// Connects head motion to the game engine and drives it at display rate.
@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var screen: GameScreen = .menu
    @Published private(set) var snapshot = GameSnapshot()
    /// Live aim, -1 (left post side) ... 1 (right), from head yaw.
    @Published private(set) var aim = 0.0
    @Published private(set) var hint: String?
    @Published var invertAim: Bool {
        didSet { PersistenceStore.shared.save(invertAim, key: Keys.invert) }
    }

    private enum Keys { static let invert = "headgoal.invertAim" }
    /// Head turn (radians) that moves the aim to full scale.
    private let aimYawRange = 0.45

    private let motion: MotionViewModel
    private let engine = GameEngine()
    private let driver = DisplayLinkDriver()
    private var bag = Set<AnyCancellable>()
    private var countdownTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?

    init(motion: MotionViewModel) {
        self.motion = motion
        invertAim = PersistenceStore.shared.load(Keys.invert, default: false)
        snapshot = engine.snapshot

        motion.poseStream
            .sink { [weak self] _ in self?.updateAim() }
            .store(in: &bag)
        motion.gestureStream
            .filter { $0 == .nod }
            .sink { [weak self] _ in self?.nodded() }
            .store(in: &bag)
        driver.onFrame = { [weak self] dt in self?.frame(dt) }
    }

    var canStart: Bool { motion.state == .streaming }

    // MARK: Flow

    func prepare() { motion.start() }

    func startMatch() {
        guard canStart else { return }
        motion.calibrate()           // current head direction becomes "straight at goal"
        engine.reset()
        snapshot = engine.snapshot
        runCountdown()
    }

    func pause() {
        guard screen == .playing || { if case .countdown = screen { return true } else { return false } }() else { return }
        countdownTask?.cancel()
        driver.stop()
        screen = .paused
    }

    func resume() {
        guard screen == .paused else { return }
        motion.calibrate()
        runCountdown()
    }

    func quitToMenu() {
        countdownTask?.cancel()
        driver.stop()
        screen = .menu
    }

    func recalibrate() { motion.calibrate() }

    // MARK: Private

    private func runCountdown() {
        countdownTask?.cancel()
        countdownTask = Task { [weak self] in
            for n in stride(from: 3, through: 1, by: -1) {
                self?.screen = .countdown(n)
                try? await Task.sleep(nanoseconds: 800_000_000)
                if Task.isCancelled { return }
            }
            self?.screen = .playing
            self?.driver.start()
        }
    }

    private func frame(_ dt: TimeInterval) {
        guard screen == .playing else { return }
        if let outcome = engine.tick(dt) {
            switch outcome {
            case .goal: FeedbackService.shared.success()
            default: FeedbackService.shared.warning()
            }
        }
        snapshot = engine.snapshot
        if snapshot.isOver {
            driver.stop()
            screen = .over
        }
        // Lost the headphones mid-match: stop the clock instead of letting balls pass unanswered.
        if motion.state != .streaming { pause() }
    }

    private func nodded() {
        guard screen == .playing else { return }
        switch engine.header(aim: aim) {
        case .struck:
            FeedbackService.shared.header()
            snapshot = engine.snapshot
        case .tooEarly:
            showHint("Too early: nod as the ball reaches the ring")
        case .noBall:
            break
        }
    }

    private func updateAim() {
        var yaw = motion.relativePose.yaw
        while yaw > .pi { yaw -= 2 * .pi }
        while yaw < -.pi { yaw += 2 * .pi }
        // CoreMotion yaw grows when turning left, so negate: turning right aims right.
        let raw = -yaw / aimYawRange * (invertAim ? -1 : 1)
        aim = min(max(raw, -1.2), 1.2)
    }

    private func showHint(_ text: String) {
        hint = text
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled { self?.hint = nil }
        }
    }
}
