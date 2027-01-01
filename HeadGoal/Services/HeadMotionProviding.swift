import Foundation

/// Abstraction over headphone motion, so it can come from Core Motion or from an iPhone across the room.
protocol HeadMotionProviding: AnyObject {
    var authorizationDenied: Bool { get }
    var isAuthorized: Bool { get }
    var isSupported: Bool { get }
    var isAvailable: Bool { get }
    var authorizationDescription: String { get }
    var audioOutputName: String { get }
    var isBluetoothOutput: Bool { get }
    /// Whose headphones they are, ready for the shirt.
    var playerName: String? { get }
    func isPermissionError(_ error: Error) -> Bool
    func start(onPose: @escaping @Sendable (HeadPose) -> Void,
               onConnection: @escaping @Sendable (Bool) -> Void,
               onError: @escaping @Sendable (Error) -> Void)
    func stop()
}
