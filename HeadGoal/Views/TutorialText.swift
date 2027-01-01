import Foundation

extension TutorialCoach.Step {
    var icon: String {
        switch self {
        case .centre: return "face.smiling"
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        case .nod: return "arrow.down"
        case .practice: return "soccerball"
        }
    }

    func title(goals: Int) -> String {
        switch self {
        case .centre: return "Look at the screen"
        case .left: return "Turn your head left"
        case .right: return "Now turn right"
        case .nod: return "Face forward and nod twice"
        case .practice: return goals == 0 ? "Your first header" : "Now with real timing"
        }
    }

    func detail(goals: Int) -> String {
        switch self {
        case .centre: return "Hold still for a moment. You are the player in green, and their head copies yours."
        case .left: return "Turning moves your aim. Keep your eyes on the screen."
        case .right: return "The dotted line shows where the ball will go."
        case .nod: return "A quick nod heads the ball, like saying yes."
        case .practice:
            return goals == 0
                ? "The ball will wait for you. Aim away from the keeper until the marker is green, then nod."
                : "The outer ring closes in as the ball arrives. Nod when the two rings meet."
        }
    }
}
