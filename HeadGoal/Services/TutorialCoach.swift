import Foundation

/// Teaches the controls one at a time and waits until the player has really done each one.
struct TutorialCoach: Equatable {
    enum Step: Int, CaseIterable { case centre, left, right, nod, practice }

    private(set) var step: Step = .centre
    private(set) var progress = 0.0
    /// Sign of the sensor's yaw when the player turned left. Tells us if aiming must be flipped.
    private(set) var leftSign = 1.0
    private let turn = 0.28       // rad (~16°)

    /// Returns the step that was just completed, if any.
    mutating func update(yaw: Double, isSteady: Bool, dt: Double) -> Step? {
        switch step {
        case .centre: progress = isSteady ? progress + dt / 1.5 : max(0, progress - dt)
        case .left:
            if abs(yaw) > turn { leftSign = yaw < 0 ? -1 : 1; progress += dt / 0.4 } else { progress = 0 }
        case .right:
            progress = yaw * leftSign < -turn ? progress + dt / 0.4 : 0
        case .nod, .practice: return nil
        }
        return progress >= 1 ? advance() : nil
    }

    mutating func nodded() -> Step? {
        guard step == .nod else { return nil }
        progress += 0.5
        return progress >= 1 ? advance() : nil
    }

    private mutating func advance() -> Step {
        let done = step
        step = Step(rawValue: step.rawValue + 1) ?? .practice
        progress = 0
        return done
    }
}
