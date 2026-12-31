import AVFoundation
import CoreMotion
import Foundation

/// Abstraction over headphone motion so view models stay testable.
protocol HeadMotionProviding: AnyObject {
    var authorizationDenied: Bool { get }
    var isAuthorized: Bool { get }
    var isSupported: Bool { get }
    var isAvailable: Bool { get }
    var authorizationDescription: String { get }
    var audioOutputName: String { get }
    var isBluetoothOutput: Bool { get }
    func start(onPose: @escaping @Sendable (HeadPose) -> Void,
               onConnection: @escaping @Sendable (Bool) -> Void,
               onError: @escaping @Sendable (Error) -> Void)
    func stop()
}

final class HeadMotionService: NSObject, HeadMotionProviding, CMHeadphoneMotionManagerDelegate {
    private var manager = CMHeadphoneMotionManager()
    private var audioSessionActive = false
    private var onConnection: (@Sendable (Bool) -> Void)?

    var authorizationDenied: Bool {
        let s = CMHeadphoneMotionManager.authorizationStatus()
        return s == .denied || s == .restricted
    }

    var isAuthorized: Bool { CMHeadphoneMotionManager.authorizationStatus() == .authorized }

    /// The Simulator can't receive headphone motion at all.
    var isSupported: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }

    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    var isBluetoothOutput: Bool {
        let types: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { types.contains($0.portType) }
    }

    var audioOutputName: String {
        AVAudioSession.sharedInstance().currentRoute.outputs.map { "\($0.portName) (\($0.portType.rawValue))" }.joined(separator: ", ")
    }

    var authorizationDescription: String {
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .notDetermined: return "not asked yet"
        case .restricted: return "restricted"
        case .denied: return "denied"
        case .authorized: return "allowed"
        @unknown default: return "unknown"
        }
    }

    func start(onPose: @escaping @Sendable (HeadPose) -> Void,
               onConnection: @escaping @Sendable (Bool) -> Void,
               onError: @escaping @Sendable (Error) -> Void) {
        self.onConnection = onConnection
        // Make the headphones the live audio route; mixWithOthers keeps other audio untouched.
        // Activation blocks the main thread briefly, so reconnect attempts don't repeat it.
        if !audioSessionActive {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            audioSessionActive = (try? session.setActive(true)) != nil
        }
        // A fresh manager per start: one started before permission was granted may never deliver.
        manager = CMHeadphoneMotionManager()
        manager.delegate = self
        manager.startConnectionStatusUpdates()
        manager.startDeviceMotionUpdates(to: .main) { motion, error in
            if let error { onError(error); return }
            guard let motion else { return }
            let a = motion.attitude
            onPose(HeadPose(pitch: a.pitch, roll: a.roll, yaw: a.yaw, time: motion.timestamp))
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        manager.stopConnectionStatusUpdates()
        manager.delegate = nil
        onConnection = nil
    }

    func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) { onConnection?(true) }
    func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) { onConnection?(false) }
}
