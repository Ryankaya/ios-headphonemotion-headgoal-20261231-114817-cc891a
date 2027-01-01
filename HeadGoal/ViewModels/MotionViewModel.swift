import AVFoundation
import Combine
import Foundation
import OSLog

/// Owns the headphone motion stream and publishes poses and nods to other view models.
@MainActor
final class MotionViewModel: ObservableObject {
    /// Not @Published: it changes 25 times a second and is read by the game loop.
    private(set) var pose: HeadPose = .zero
    @Published private(set) var state: ConnectionState = .idle
    @Published private(set) var errorMessage: String?
    @Published private(set) var headphonesConnected = false
    private(set) var sampleCount = 0
    /// False when the phone is playing through its speaker, e.g. because the AirPods moved to a Mac.
    @Published private(set) var headphonesAreOutput = false

    @Published private(set) var playerName: String?

    let poseStream = PassthroughSubject<HeadPose, Never>()
    /// Nods, with yaw relative to the calibrated centre.
    let nodStream = PassthroughSubject<HeaderDetector.Nod, Never>()

    private let service: HeadMotionProviding
    private var detector = HeaderDetector()
    private var reference: HeadPose = .zero

    private let log = Logger(subsystem: "com.ryankaya.headgoal", category: "HeadMotion")
    private var watchdog: Task<Void, Never>?
    private var routeObserver: AnyCancellable?
    private var lastActivity = Date()
    private var startedAuthorized = false
    /// Silence tolerated while streaming, and while waiting for the first sample.
    private let stallTimeout: TimeInterval = 2
    private let retryInterval: TimeInterval = 5

    init(service: HeadMotionProviding) {
        self.service = service
        routeObserver = NotificationCenter.default
            .publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.headphonesAreOutput = self.service.isBluetoothOutput
                self.updatePlayerName()
                self.reconnectIfNeeded(reason: "audio route changed")
            }
    }

    var isRunning: Bool { state == .streaming || state == .waitingForHeadphones }

    /// Pose relative to the calibrated "looking straight at the goal" position.
    var relativePose: HeadPose {
        HeadPose(pitch: pose.pitch - reference.pitch, roll: pose.roll - reference.roll,
                 yaw: HeadPose.wrap(pose.yaw - reference.yaw), time: pose.time)
    }

    func start() {
        guard !isRunning else { return }
        errorMessage = nil
        if service.authorizationDenied { state = .denied; return }
        guard service.isSupported else { state = .unsupported; return }
        // isDeviceMotionAvailable can be true with no headphones connected, so it says nothing about the
        // connection. Starting updates is what triggers the permission prompt and connection callbacks.
        sampleCount = 0
        state = .waitingForHeadphones
        beginUpdates(reason: "start")
        startWatchdog()
    }

    /// Restart the sensor stream if it should be running but isn't delivering.
    func reconnectIfNeeded(reason: String) {
        guard state == .waitingForHeadphones else { return }
        beginUpdates(reason: reason)
    }

    private func startWatchdog() {
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                self.checkStream()
            }
        }
    }

    private func checkStream() {
        guard isRunning else { return }
        updatePlayerName()
        let onHeadphones = service.isBluetoothOutput
        if headphonesAreOutput != onHeadphones { headphonesAreOutput = onHeadphones }
        if service.authorizationDenied { stop(); state = .denied; return }
        let silence = Date().timeIntervalSince(lastActivity)
        if state == .streaming, silence > stallTimeout {
            state = .waitingForHeadphones
            beginUpdates(reason: "stream stalled")
        } else if state == .waitingForHeadphones, service.isAuthorized {
            // While the permission prompt is up, leave the pending request alone.
            if !startedAuthorized {
                beginUpdates(reason: "permission granted")
            } else if silence > retryInterval {
                beginUpdates(reason: "no data yet")
            }
        }
    }

    private func updatePlayerName() {
        // Keep the shirt as it is while the headphones are briefly away.
        guard let name = service.playerName, name != playerName else { return }
        playerName = name
    }

    private func beginUpdates(reason: String) {
        service.stop()
        detector.reset()
        lastActivity = Date()
        startedAuthorized = service.isAuthorized
        log.notice("Starting updates (\(reason, privacy: .public)). \(self.diagnostics, privacy: .public)")
        service.start(
            onPose: { [weak self] pose in Task { @MainActor in self?.handle(pose) } },
            onConnection: { [weak self] connected in
                Task { @MainActor in
                    guard let self else { return }
                    self.log.notice("Headphones connected: \(connected)")
                    self.headphonesConnected = connected
                    if !connected, self.isRunning { self.state = .waitingForHeadphones }
                }
            },
            onError: { [weak self] error in
                Task { @MainActor in
                    guard let self else { return }
                    self.log.error("Motion error: \(error as NSError, privacy: .public)")
                    if self.service.isPermissionError(error) {
                        self.stop(); self.state = .denied
                    } else {
                        self.errorMessage = error.localizedDescription
                    }
                }
            })
    }

    var diagnostics: String {
        "Permission: \(service.authorizationDescription) · sensor available: \(service.isAvailable ? "yes" : "no") · connected: \(headphonesConnected ? "yes" : "no") · samples: \(sampleCount)\nAudio output: \(service.audioOutputName.isEmpty ? "none" : service.audioOutputName)"
    }

    func stop() {
        watchdog?.cancel()
        service.stop()
        headphonesConnected = false
        state = .idle
    }

    /// Makes the current head position "straight ahead".
    func calibrate() {
        reference = pose
        detector.reset()
    }

    /// Slowly absorbs sensor drift while the player is looking roughly straight ahead.
    func absorbDrift(_ dt: Double) {
        let yaw = relativePose.yaw
        guard abs(yaw) < 0.12 else { return }
        reference.yaw += yaw * min(1, dt * 0.5)
    }

    private func handle(_ raw: HeadPose) {
        guard isRunning else { return }
        if state != .streaming {
            log.notice("Streaming")
            state = .streaming
            updatePlayerName()
            headphonesConnected = true
            errorMessage = nil
        }
        lastActivity = Date()
        sampleCount += 1
        pose = raw
        poseStream.send(raw)
        if var nod = detector.ingest(raw) {
            nod.yaw = HeadPose.wrap(nod.yaw - reference.yaw)
            nodStream.send(nod)
        }
    }
}
