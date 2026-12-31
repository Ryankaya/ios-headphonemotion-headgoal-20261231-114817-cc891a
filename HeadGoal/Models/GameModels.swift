import CoreGraphics
import Foundation

struct GameConfig {
    var startingLives = 3
    var crossDuration: TimeInterval = 2.0
    /// Fraction of the cross during which a nod connects with the ball.
    var windowStart = 0.72
    var windowEnd = 1.0
    var lateGrace = 0.1
    var shotDuration: TimeInterval = 0.55
    var launchDelay: TimeInterval = 0.8
    var feedbackDuration: TimeInterval = 1.0
    /// Normalised field geometry (0...1).
    var headerPoint = CGPoint(x: 0.5, y: 0.80)
    var goalY = 0.14
    var postHalfWidth = 0.30
    var aimSpan = 0.36            // aim of ±1 lands this far from centre
    var keeperAmplitude = 0.22
    var keeperHalfWidth = 0.075
    var keeperSpeed = 2.2         // rad/s
    var cornerBonusDistance = 0.20
}

enum Outcome: Equatable {
    case goal(points: Int)
    case saved
    case wide
    case late

    var message: String {
        switch self {
        case .goal(let p): return p > 1 ? "GOAL! +\(p) top corner" : "GOAL!"
        case .saved: return "Saved!"
        case .wide: return "Wide!"
        case .late: return "Too late!"
        }
    }
}

enum HeaderResult: Equatable {
    case noBall, tooEarly, struck
}

enum BallPhase: Equatable {
    case idle, crossing, shot, feedback
}

struct GameSnapshot: Equatable {
    var phase: BallPhase = .idle
    var ball = CGPoint(x: 0.5, y: 0.8)
    var ballVisible = false
    var keeperX = 0.5
    var score = 0
    var lives = 3
    var inWindow = false
    var message: String?
    var isOver = false
}
