import Foundation

/// Decides whether a nod was a power header by comparing it with the player's own usual nod.
struct PowerMeter: Codable, Equatable {
    private(set) var usualSpeed = 1.9      // rad/s
    private static let limits = 1.2...2.6
    static let factor = 1.55

    /// Learns from a deliberately normal nod, as in the tutorial.
    mutating func learn(_ speed: Double) { usualSpeed = clamp(usualSpeed * 0.4 + speed * 0.6) }

    mutating func isPower(_ speed: Double) -> Bool {
        let power = speed >= usualSpeed * Self.factor
        // Only ordinary nods move the baseline, so frequent power shots don't raise the bar.
        if !power { usualSpeed = clamp(usualSpeed * 0.92 + speed * 0.08) }
        return power
    }

    private func clamp(_ v: Double) -> Double { min(max(v, Self.limits.lowerBound), Self.limits.upperBound) }
}
