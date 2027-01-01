import Foundation
import QuartzCore

/// Head movement measured by an iPhone. Permission and AirPods are the iPhone's business; this only relays.
final class RemoteHeadMotionService: HeadMotionProviding {
    private var onPose: (@Sendable (HeadPose) -> Void)?
    private var onConnection: (@Sendable (Bool) -> Void)?
    /// Smallest gap seen between the two devices' clocks: a sample that travelled without being held up.
    private var bestOffset: Double?

    private(set) var isBluetoothOutput = false
    var playerName: String?
    let authorizationDenied = false
    let isAuthorized = true
    let isSupported = true
    let isAvailable = true
    let authorizationDescription = "on iPhone"
    let audioOutputName = "iPhone"

    func isPermissionError(_ error: Error) -> Bool { false }

    func start(onPose: @escaping @Sendable (HeadPose) -> Void,
               onConnection: @escaping @Sendable (Bool) -> Void,
               onError: @escaping @Sendable (Error) -> Void) {
        self.onPose = onPose
        self.onConnection = onConnection
    }

    func stop() {
        onPose = nil
        onConnection = nil
    }

    func received(_ pose: HeadPose) {
        let offset = CACurrentMediaTime() - pose.time
        // Creeping up a little each sample follows the clocks as they drift apart.
        let best = min(offset, (bestOffset ?? offset) + 0.0001)
        bestOffset = best
        var pose = pose
        pose.lateness = min(offset - best, 0.25)
        onPose?(pose)
    }

    func updated(_ state: ConnectionState, headphonesAreOutput: Bool) {
        isBluetoothOutput = headphonesAreOutput
        if state != .streaming { onConnection?(false) }
    }

    func disconnected() {
        bestOffset = nil
        isBluetoothOutput = false
        playerName = nil
        onConnection?(false)
    }
}
