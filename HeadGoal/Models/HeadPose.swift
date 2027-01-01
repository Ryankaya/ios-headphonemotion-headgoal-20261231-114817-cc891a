import Foundation

/// Head orientation in radians, as reported by the headphones' motion sensors.
struct HeadPose: Codable, Equatable {
    var pitch: Double
    var roll: Double
    var yaw: Double
    var time: TimeInterval
    /// Seconds this sample was held up on its way here, beyond the usual delay.
    var lateness = 0.0

    static let zero = HeadPose(pitch: 0, roll: 0, yaw: 0, time: 0)

    /// Wraps an angle to -π...π.
    static func wrap(_ angle: Double) -> Double { atan2(sin(angle), cos(angle)) }
}

enum ConnectionState: String, Codable {
    case unsupported
    case denied
    case idle
    case waitingForHeadphones
    case streaming
}
