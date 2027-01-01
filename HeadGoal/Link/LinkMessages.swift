import Foundation

/// What the iPhone and the Apple TV say to each other. The TV runs the game; the iPhone owns the AirPods.
enum LinkProtocol {
    static let serviceType = "_headgoal._tcp"
    /// Raise when messages change in a way older versions can't read.
    static let version = 1
    /// No real message comes close, so anything larger isn't from this app.
    static let maxMessageSize = 4096
}

enum PhoneMessage: Codable {
    case hello(version: Int, name: String)
    /// Sent twice a second, so it also tells the TV that the iPhone is still there.
    case status(ConnectionState, headphonesAreOutput: Bool)
    case pose(HeadPose)
    case player(name: String)
    case recentre
    case togglePause
}

enum TVMessage: Codable {
    enum Activity: String, Codable { case menu, playing, paused }
    enum Refusal: String, Codable { case busy, versionMismatch }

    case welcome
    case refused(Refusal)
    case activity(Activity)
    case effect(SoundEffect)
    case ball(azimuth: Double, distance: Double, progress: Double)
    case stopBall
    case gap(azimuth: Double, isFacing: Bool)
    case say(String)
    case silence
    case feedback(FeedbackKind)
}
