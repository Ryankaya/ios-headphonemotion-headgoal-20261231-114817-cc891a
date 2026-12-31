import CoreGraphics
import Foundation

/// Deterministic game rules. No UI, no sensors: it is fed time steps and header events.
final class GameEngine {
    private(set) var snapshot: GameSnapshot
    let config: GameConfig

    private let randomSide: () -> Bool
    private var clock = 0.0
    private var crossTime = 0.0
    private var shotTime = 0.0
    private var idleTimer = 0.0
    private var feedbackTimer = 0.0
    private var fromLeft = true
    private var shotFrom = CGPoint.zero
    private var shotTargetX = 0.5

    init(config: GameConfig = GameConfig(), randomSide: @escaping () -> Bool = { Bool.random() }) {
        self.config = config
        self.randomSide = randomSide
        snapshot = GameSnapshot(lives: config.startingLives)
        snapshot.keeperX = 0.5
    }

    func reset() {
        snapshot = GameSnapshot(lives: config.startingLives)
        clock = 0
        idleTimer = config.launchDelay
    }

    /// Where the goalkeeper stands at the current clock.
    var keeperX: Double { 0.5 + config.keeperAmplitude * sin(clock * config.keeperSpeed) }

    @discardableResult
    func tick(_ dt: TimeInterval) -> Outcome? {
        guard !snapshot.isOver else { return nil }
        clock += dt
        snapshot.keeperX = keeperX

        switch snapshot.phase {
        case .idle:
            idleTimer -= dt
            if idleTimer <= 0 { launch() }
        case .crossing:
            crossTime += dt
            let p = crossTime / config.crossDuration
            snapshot.ball = crossPosition(progress: p)
            snapshot.inWindow = p >= config.windowStart && p <= config.windowEnd
            if p > config.windowEnd + config.lateGrace {
                return resolve(.late)
            }
        case .shot:
            shotTime += dt
            let q = min(shotTime / config.shotDuration, 1)
            snapshot.ball = CGPoint(x: shotFrom.x + (shotTargetX - shotFrom.x) * q,
                                    y: shotFrom.y + (config.goalY - shotFrom.y) * q)
            if q >= 1 { return resolve(shotOutcome()) }
        case .feedback:
            feedbackTimer -= dt
            if feedbackTimer <= 0 {
                snapshot.message = nil
                snapshot.ballVisible = false
                if snapshot.lives <= 0 { snapshot.isOver = true }
                snapshot.phase = .idle
                idleTimer = 0.4
            }
        }
        return nil
    }

    /// Player nodded. `aim` in -1...1 (left...right of the goal centre).
    func header(aim: Double) -> HeaderResult {
        guard snapshot.phase == .crossing else { return .noBall }
        let p = crossTime / config.crossDuration
        guard p >= config.windowStart else { return .tooEarly }
        shotFrom = snapshot.ball
        shotTargetX = 0.5 + min(max(aim, -1.5), 1.5) * config.aimSpan
        shotTime = 0
        snapshot.phase = .shot
        snapshot.inWindow = false
        return .struck
    }

    // MARK: Private

    private func launch() {
        fromLeft = randomSide()
        crossTime = 0
        snapshot.phase = .crossing
        snapshot.ballVisible = true
        snapshot.ball = crossPosition(progress: 0)
    }

    /// Curved cross from a side line to the header point.
    private func crossPosition(progress p: Double) -> CGPoint {
        let startX = fromLeft ? -0.05 : 1.05
        let startY = 0.52
        let x = startX + (config.headerPoint.x - startX) * p
        let y = startY + (config.headerPoint.y - startY) * p - 4 * 0.16 * p * (1 - p)
        return CGPoint(x: x, y: y)
    }

    private func shotOutcome() -> Outcome {
        let offset = abs(shotTargetX - 0.5)
        if offset > config.postHalfWidth { return .wide }
        if abs(shotTargetX - snapshot.keeperX) < config.keeperHalfWidth + 0.02 { return .saved }
        return .goal(points: offset > config.cornerBonusDistance ? 2 : 1)
    }

    private func resolve(_ outcome: Outcome) -> Outcome {
        switch outcome {
        case .goal(let points): snapshot.score += points
        default: snapshot.lives -= 1
        }
        snapshot.message = outcome.message
        snapshot.phase = .feedback
        snapshot.inWindow = false
        feedbackTimer = config.feedbackDuration
        return outcome
    }
}
