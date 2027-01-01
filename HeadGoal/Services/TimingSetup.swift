import Foundation

/// Measures how late nods register on this TV: the picture, the network and the sensors all add delay.
/// The player nods along to a few practice balls and the typical error becomes the correction.
struct TimingSetup {
    static let limits = 0.05...0.40
    static let nodsNeeded = 5
    private let lead = 2.0, tail = 0.6

    private var clock = 0.0
    private var beatIndex = 0
    private var side = 1.0
    private var hasNodded = false
    private var offsets: [Double] = []

    var progress: Double { min(Double(offsets.count) / Double(Self.nodsNeeded), 1) }

    /// The same ball and rings as in a match, so the same delays apply.
    var snapshot: GameSnapshot {
        var s = GameSnapshot()
        s.phase = .crossing
        s.side = side
        s.crossProgress = clock / lead
        s.timeToContact = lead - clock
        return s
    }

    /// Returns the beats passed: true for the one at contact.
    mutating func tick(_ dt: Double) -> [Bool] {
        clock += dt
        var beats: [Bool] = []
        if beatIndex < GameRules.beats.count, clock >= lead + GameRules.beats[beatIndex] {
            beatIndex += 1
            beats.append(beatIndex == GameRules.beats.count)
        }
        if clock >= lead + tail {
            clock -= lead + tail
            beatIndex = 0
            side = -side
            hasNodded = false
        }
        return beats
    }

    /// Returns the measured delay once the last nods agree with each other.
    mutating func nodded(lateness: Double) -> Double? {
        let offset = clock - lead - lateness
        guard !hasNodded, offset > -0.3 else { return nil }
        hasNodded = true
        offsets.append(offset)
        guard offsets.count >= Self.nodsNeeded else { return nil }
        let recent = offsets.suffix(Self.nodsNeeded).sorted()
        guard recent[3] - recent[1] < 0.15 else { return nil }
        return min(max(recent[2], Self.limits.lowerBound), Self.limits.upperBound)
    }
}
