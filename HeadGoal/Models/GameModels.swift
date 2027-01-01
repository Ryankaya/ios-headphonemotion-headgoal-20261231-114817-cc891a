import Foundation

/// Horizontal positions are in "goal units": -1 is the left post, 0 the centre, 1 the right post.
enum GameRules {
    static let perfectWindow = 0.13        // seconds either side of contact
    static let goodWindow = 0.34
    static let blindGoodWindow = 0.45      // no rings to watch, so more forgiving
    static let powerSpread = 1.12          // power shots fly wider than aimed
    static let sensorLatency = 0.10        // Bluetooth + recognition delay, credited back to the player
    static let keeperHalfWidth = 0.16
    static let defenderHalfWidth = 0.13
    static let bonusHalfWidth = 0.16
    static let postEdge = 0.97
    static let cornerEdge = 0.68
    static let maxAim = 1.25
    static let startingLives = 3
    static let feedbackDuration = 1.5
    static let beats = [-0.9, -0.45, 0.0]  // audio count-in, relative to contact
}

enum TimingGrade: Equatable { case good, perfect }

struct ShotResult: Equatable {
    enum Kind: Equatable { case goal, saved, blocked, wide, missed }
    let kind: Kind
    var points = 0
    var tags: [String] = []
    /// Replaces the standard advice when the rules know something more specific.
    var note: String?

    var title: String {
        switch kind {
        case .goal: return "GOAL!"
        case .saved: return "SAVED"
        case .blocked: return "BLOCKED"
        case .wide: return "WIDE"
        case .missed: return "MISSED IT"
        }
    }

    /// What to do differently next time.
    var advice: String {
        if let note { return note }
        switch kind {
        case .goal: return tags.joined(separator: "  ·  ")
        case .saved: return "Aim further away from the keeper"
        case .blocked: return "Aim around defenders, or time it perfectly"
        case .wide: return "Turn your head a little less"
        case .missed: return "Nod when the two rings meet"
        }
    }
}

enum BallPhase: Equatable { case idle, crossing, shot, feedback }
enum HeaderResult: Equatable { case noBall, tooEarly, struck(TimingGrade) }
enum AimStatus: Equatable { case open, covered, wide }

enum GameEvent: Equatable {
    case launched
    case beat(isContact: Bool)
    case resolved(ShotResult)
    case finished(won: Bool)
}

struct GameSnapshot: Equatable {
    var phase: BallPhase = .idle
    var side = -1.0                // wing the cross comes from
    var curve = 0.0
    var crossProgress = 0.0
    var timeToContact = 1.0
    var isHeld = false             // practice: ball waits for the player
    var keeper = 0.0
    var dive = 0.0                 // signed distance covered by the dive
    var defenders: [Double] = []
    var bonus: Double?
    var target = 0.0
    var shotProgress = 0.0
    var grade: TimingGrade = .good
    var isPower = false
    var result: ShotResult?
    var feedbackTime = 0.0
    var score = 0
    var goals = 0
    var goalsToWin: Int?
    var lives = GameRules.startingLives
    var streak = 0
    var bestStreak = 0

    var multiplier: Int { min(1 + streak / 2, 4) }
}

enum GameMode: Equatable {
    case practice
    case cup(Int)
    case survival
    case blind
}

struct MatchResult: Equatable {
    let mode: GameMode
    let won: Bool
    let score: Int
    let goals: Int
    let stars: Int
    let bestStreak: Int
    let isNewBest: Bool
}

struct PlayerProgress: Codable, Equatable {
    var tutorialDone = false
    var stars: [Int: Int] = [:]
    var survivalBest = 0
    /// Optional so progress saved by earlier versions still loads.
    var blindBest: Int?

    /// The best of two devices' progress. Nothing is ever lost, whichever device played last.
    func merged(with other: PlayerProgress) -> PlayerProgress {
        var m = self
        m.tutorialDone = tutorialDone || other.tutorialDone
        m.stars = stars.merging(other.stars, uniquingKeysWith: max)
        m.survivalBest = max(survivalBest, other.survivalBest)
        m.blindBest = [blindBest, other.blindBest].compactMap { $0 }.max()
        return m
    }

    func isUnlocked(_ index: Int) -> Bool { index == 0 || (stars[index - 1] ?? 0) > 0 }
    var nextRound: Int { Round.cup.indices.first { (stars[$0] ?? 0) == 0 } ?? Round.cup.count - 1 }
    var totalStars: Int { stars.values.reduce(0, +) }
}
