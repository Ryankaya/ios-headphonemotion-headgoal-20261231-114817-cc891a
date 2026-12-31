import Foundation

enum Weather { case clear, rain }

/// Difficulty settings plus the text that introduces the round's new rule.
struct Round: Equatable {
    var name: String
    var icon: String
    var lesson: String
    var goalsToWin: Int?
    var crossDuration: Double
    var keeperSpeed: Double
    var keeperRange: Double
    var keeperReach: Double
    var defenders: [Double] = []
    var defenderDrift = 0.0
    var hasBonus = false
    var curve = 0.0
    var weather: Weather = .clear
    /// Blind Header: half-width of the only gap in the goal.
    var gapHalfWidth: Double?

    static let practice = Round(name: "Practice", icon: "figure.soccer", lesson: "", goalsToWin: 2,
                                crossDuration: 3.4, keeperSpeed: 0, keeperRange: 0, keeperReach: 0)

    static let cup: [Round] = [
        Round(name: "Park Kickabout", icon: "leaf.fill",
              lesson: "Turn to aim at the empty side of the goal, then nod. This keeper hardly moves.",
              goalsToWin: 3, crossDuration: 3.0, keeperSpeed: 0.6, keeperRange: 0.25, keeperReach: 0.12),
        Round(name: "Sunday League", icon: "figure.run",
              lesson: "This keeper patrols the goal. Wait and see which side opens up before you nod.",
              goalsToWin: 4, crossDuration: 2.8, keeperSpeed: 1.0, keeperRange: 0.5, keeperReach: 0.18),
        Round(name: "Target Night", icon: "target",
              lesson: "Hit the gold star in the goal for 100 extra points.",
              goalsToWin: 4, crossDuration: 2.7, keeperSpeed: 1.0, keeperRange: 0.5, keeperReach: 0.2, hasBonus: true),
        Round(name: "Crowded Box", icon: "person.fill",
              lesson: "A defender blocks part of the goal. Aim around them. Perfect timing sends the ball over their head.",
              goalsToWin: 4, crossDuration: 2.6, keeperSpeed: 1.0, keeperRange: 0.45, keeperReach: 0.2, defenders: [0.5]),
        Round(name: "Storm Derby", icon: "cloud.rain.fill",
              lesson: "The wind bends every cross. Ignore the ball's path and watch the rings.",
              goalsToWin: 5, crossDuration: 2.4, keeperSpeed: 1.1, keeperRange: 0.5, keeperReach: 0.24, curve: 1, weather: .rain),
        Round(name: "The Cat", icon: "hand.raised.fill",
              lesson: "This keeper dives a long way. Go for the corners, or nod harder for a power shot they can't reach.",
              goalsToWin: 5, crossDuration: 2.5, keeperSpeed: 0.9, keeperRange: 0.3, keeperReach: 0.48),
        Round(name: "Semi-Final", icon: "person.2.fill",
              lesson: "Two defenders on the move. Pick your gap late.",
              goalsToWin: 5, crossDuration: 2.3, keeperSpeed: 1.2, keeperRange: 0.45, keeperReach: 0.26,
              defenders: [-0.5, 0.5], defenderDrift: 0.2),
        Round(name: "The Final", icon: "trophy.fill",
              lesson: "Everything at once: fast curving crosses, a diving keeper, a defender and gold stars.",
              goalsToWin: 6, crossDuration: 2.1, keeperSpeed: 1.3, keeperRange: 0.45, keeperReach: 0.38,
              defenders: [-0.45], defenderDrift: 0.25, hasBonus: true, curve: 1, weather: .rain)
    ]

    /// Blind Header: a sound marks the gap, which narrows as you score.
    static func blind(goals: Int) -> Round {
        let d = min(Double(goals) / 15, 1)
        return Round(name: "Blind Header", icon: "ear.fill", lesson: "", goalsToWin: nil,
                     crossDuration: 3.8 - 1.0 * d, keeperSpeed: 0, keeperRange: 0, keeperReach: 2,
                     gapHalfWidth: 0.40 - 0.14 * d)
    }

    /// Survival gets steadily harder over the first 20 goals.
    static func survival(goals: Int) -> Round {
        let d = min(Double(goals) / 20, 1)
        return Round(name: "Survival", icon: "flame.fill", lesson: "", goalsToWin: nil,
                     crossDuration: 2.9 - 1.1 * d, keeperSpeed: 0.7 + 0.8 * d, keeperRange: 0.35 + 0.15 * d,
                     keeperReach: 0.14 + 0.28 * d, defenders: goals >= 8 ? [0.45] : [],
                     defenderDrift: 0.25, hasBonus: goals >= 3, curve: goals >= 12 ? 1 : 0)
    }
}
