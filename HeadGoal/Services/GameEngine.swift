import Foundation

/// Game rules with no UI, sensors or wall clock: fed time steps and headers, returns events.
final class GameEngine {
    private(set) var snapshot = GameSnapshot()
    private(set) var mode: GameMode = .practice
    private(set) var round: Round = .practice

    /// Typical delay between a nod and the game hearing about it, credited back to the player.
    var latency = GameRules.sensorLatency

    private let random: () -> Double       // 0..<1
    private var crossTime = 0.0
    private var idleTime = 0.0
    private var keeperPhase = 0.0
    private var defenderPhase = 0.0
    private var beatIndex = 0
    private var finished = false
    /// Guided ball: waits for the player and costs no life, until the first goal.
    private var isGuided = false

    init(random: @escaping () -> Double = { Double.random(in: 0..<1) }) { self.random = random }

    private var goodWindow: Double { mode == .blind ? GameRules.blindGoodWindow : GameRules.goodWindow }

    func start(_ mode: GameMode, guided: Bool = false) {
        self.mode = mode
        switch mode {
        case .practice: round = .practice
        case .cup(let i): round = Round.cup[i]
        case .survival: round = .survival(goals: 0)
        case .blind: round = .blind(goals: 0)
        }
        isGuided = guided || mode == .practice
        snapshot = GameSnapshot()
        snapshot.goalsToWin = round.goalsToWin
        snapshot.defenders = round.defenders
        keeperPhase = 0
        defenderPhase = 0
        finished = false
        idleTime = 0.8
    }

    func tick(_ dt: Double) -> [GameEvent] {
        guard !finished else { return [] }
        switch snapshot.phase {
        case .idle:
            patrol(dt)
            idleTime -= dt
            if idleTime <= 0 { launch(); return [.launched] }
        case .crossing:
            patrol(dt)
            return advanceCross(dt)
        case .shot:
            snapshot.shotProgress = min(snapshot.shotProgress + dt / (snapshot.isPower ? 0.32 : snapshot.grade == .perfect ? 0.42 : 0.6), 1)
            if snapshot.shotProgress >= 1 { return [.resolved(resolve(shotKind()))] }
        case .feedback:
            snapshot.feedbackTime += dt
            // A ball nobody headed keeps falling past the player.
            if snapshot.result?.kind == .missed { snapshot.crossProgress += dt / round.crossDuration }
            if snapshot.feedbackTime >= GameRules.feedbackDuration { return endFeedback() }
        }
        return []
    }

    func header(aim: Double, isPower: Bool = false, lateness: Double = 0) -> HeaderResult {
        guard snapshot.phase == .crossing else { return .noBall }
        let error = crossTime - latency - lateness - round.crossDuration
        if !snapshot.isHeld, error < -goodWindow { return .tooEarly }
        let grade: TimingGrade = snapshot.isHeld || abs(error) <= GameRules.perfectWindow ? .perfect : .good
        snapshot.isHeld = false
        snapshot.grade = grade
        snapshot.isPower = isPower
        let spread = isPower ? GameRules.powerSpread : 1
        snapshot.target = min(max(aim * spread, -GameRules.maxAim), GameRules.maxAim)
        snapshot.shotProgress = 0
        let reach = diveReach(grade, isPower)
        snapshot.dive = min(max(snapshot.target - snapshot.keeper, -reach), reach)
        snapshot.phase = .shot
        return .struck(grade)
    }

    /// Would a normally timed header at `aim` go in right now?
    func status(aim: Double) -> AimStatus {
        if abs(aim) > GameRules.postEdge { return .wide }
        return isSaved(aim, .good, false) || isBlocked(aim, .good) ? .covered : .open
    }

    // MARK: Movement

    private func patrol(_ dt: Double) {
        keeperPhase += dt * round.keeperSpeed
        defenderPhase += dt * 0.9
        // Practice keeper stands aside so the first headers succeed.
        snapshot.keeper = mode == .practice ? 0.62 : round.keeperRange * sin(keeperPhase)
        snapshot.defenders = round.defenders.map { $0 + round.defenderDrift * sin(defenderPhase) }
    }

    private func launch() {
        if mode == .survival || mode == .blind {
            round = mode == .blind ? .blind(goals: snapshot.goals) : .survival(goals: snapshot.goals)
            snapshot.defenders = round.defenders
        }
        crossTime = 0
        beatIndex = 0
        snapshot.phase = .crossing
        snapshot.crossProgress = 0
        snapshot.timeToContact = round.crossDuration
        snapshot.side = random() < 0.5 ? -1 : 1
        snapshot.curve = round.curve * (random() * 2 - 1)
        snapshot.dive = 0
        snapshot.result = nil
        let spots = [-0.78, -0.4, 0.4, 0.78]
        snapshot.bonus = round.hasBonus ? spots[min(Int(random() * 4), 3)] : nil
        if round.gapHalfWidth != nil { snapshot.bonus = random() * 1.5 - 0.75 }
    }

    private func advanceCross(_ dt: Double) -> [GameEvent] {
        if snapshot.isHeld { return [] }
        crossTime += dt
        var events: [GameEvent] = []
        if beatIndex < GameRules.beats.count, crossTime >= round.crossDuration + GameRules.beats[beatIndex] {
            beatIndex += 1
            events.append(.beat(isContact: beatIndex == GameRules.beats.count))
        }
        // A guided ball stops at the player until they nod.
        if isGuided, snapshot.goals == 0, crossTime >= round.crossDuration {
            crossTime = round.crossDuration
            snapshot.isHeld = true
        }
        snapshot.crossProgress = crossTime / round.crossDuration
        snapshot.timeToContact = round.crossDuration - crossTime
        if -snapshot.timeToContact > goodWindow + latency {
            events.append(.resolved(resolve(.missed)))
        }
        return events
    }

    // MARK: Outcome

    private func diveReach(_ grade: TimingGrade, _ isPower: Bool) -> Double {
        round.keeperReach * (grade == .perfect ? 0.35 : 1) * (isPower ? 0.55 : 1)
    }

    private func isSaved(_ u: Double, _ grade: TimingGrade, _ isPower: Bool) -> Bool {
        if let gap = round.gapHalfWidth { return abs(u - (snapshot.bonus ?? 0)) > gap }
        return abs(u - snapshot.keeper) < GameRules.keeperHalfWidth + diveReach(grade, isPower)
    }

    private func isBlocked(_ u: Double, _ grade: TimingGrade) -> Bool {
        grade != .perfect && snapshot.defenders.contains { abs($0 - u) < GameRules.defenderHalfWidth }
    }

    private func shotKind() -> ShotResult.Kind {
        let u = snapshot.target
        if abs(u) > GameRules.postEdge { return .wide }
        if isBlocked(u, snapshot.grade) { return .blocked }
        return isSaved(u, snapshot.grade, snapshot.isPower) ? .saved : .goal
    }

    private func resolve(_ kind: ShotResult.Kind) -> ShotResult {
        var result = ShotResult(kind: kind)
        if kind == .goal {
            var points = 100
            if snapshot.grade == .perfect { points += 50; result.tags.append("Perfect +50") }
            if abs(snapshot.target) > GameRules.cornerEdge { points += 50; result.tags.append("Corner +50") }
            if snapshot.isPower { points += 50; result.tags.append("Power +50") }
            if round.hasBonus, let b = snapshot.bonus, abs(b - snapshot.target) < GameRules.bonusHalfWidth {
                points += 100; result.tags.append("Gold star +100")
            }
            snapshot.goals += 1
            snapshot.streak += 1
            snapshot.bestStreak = max(snapshot.bestStreak, snapshot.streak)
            if snapshot.multiplier > 1 { result.tags.append("Streak ×\(snapshot.multiplier)") }
            result.points = points * snapshot.multiplier
            snapshot.score += result.points
        } else {
            snapshot.streak = 0
            if !(mode == .practice || (isGuided && snapshot.goals == 0)) { snapshot.lives -= 1 }
            if mode == .blind, kind == .saved || kind == .wide, let gap = snapshot.bonus {
                result.note = "The gap was further \(gap < snapshot.target ? "left" : "right")"
            }
        }
        snapshot.result = result
        snapshot.feedbackTime = 0
        snapshot.phase = .feedback
        return result
    }

    private func endFeedback() -> [GameEvent] {
        snapshot.phase = .idle
        snapshot.result = nil
        snapshot.dive = 0
        snapshot.bonus = nil
        idleTime = 0.5
        if let goal = snapshot.goalsToWin, snapshot.goals >= goal { finished = true; return [.finished(won: true)] }
        if snapshot.lives <= 0 { finished = true; return [.finished(won: false)] }
        return []
    }
}
