import Combine
import Foundation
import Network
import UIKit

/// iPhone side of Apple TV play: finds the TV, sends it head movement, and plays its sounds in the AirPods.
@MainActor
final class TVRemoteViewModel: ObservableObject {
    enum Phase: Equatable { case searching, connecting(String), connected(String) }

    @Published private(set) var phase: Phase = .searching
    @Published private(set) var tvNames: [String] = []
    @Published private(set) var activity: TVMessage.Activity = .menu
    @Published private(set) var problem: String?
    /// The last TV that accepted this iPhone, so it only has to be chosen once.
    @Published private(set) var rememberedTV: String? { didSet { store.save(rememberedTV, key: Self.rememberedKey) } }
    private static let rememberedKey = "headgoal.tv"

    private let motion: MotionViewModel
    private let store: PersistenceStore
    private let sound = SoundService()
    private var browser: NWBrowser?
    private var endpoints: [String: NWEndpoint] = [:]
    private var link: LinkConnection?
    /// The TV the player chose. Kept through dropouts, so the iPhone reconnects by itself.
    private var chosen: String?
    private var heartbeat: Task<Void, Never>?
    private var bag = Set<AnyCancellable>()

    init(motion: MotionViewModel, store: PersistenceStore = .shared) {
        self.motion = motion
        self.store = store
        rememberedTV = store.load(Self.rememberedKey, default: nil)
        motion.poseStream.sink { [weak self] pose in
            self?.link?.send(PhoneMessage.pose(pose), canDrop: true)
        }.store(in: &bag)
    }

    // MARK: Lifecycle

    func open() {
        guard browser == nil else { return }
        problem = nil
        chosen = chosen ?? rememberedTV
        phase = chosen.map { .connecting($0) } ?? .searching
        startBrowsing()
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                self?.beat()
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    /// Stops talking to the TV but remembers it, for when the app comes back.
    func suspend() {
        heartbeat?.cancel()
        browser?.cancel()
        browser = nil
        drop()
        endpoints = [:]
        tvNames = []
    }

    func leave() {
        chosen = nil
        suspend()
    }

    // MARK: Actions

    func connect(to name: String) {
        link?.close()
        link = nil
        chosen = name
        problem = nil
        connectIfPossible()
    }

    func recentre() {
        link?.send(PhoneMessage.recentre)
    }

    func togglePause() {
        link?.send(PhoneMessage.togglePause)
    }

    // MARK: Connection

    private func startBrowsing() {
        let b = NWBrowser(for: .bonjour(type: LinkProtocol.serviceType, domain: nil), using: LinkConnection.parameters)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated { self?.found(results) }
        }
        b.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .waiting(.dns(DNSServiceErrorType(kDNSServiceErr_PolicyDenied))):
                    self?.problem = "Head Goal can't look for your Apple TV. Allow it in Settings > Privacy & Security > Local Network."
                case .ready: self?.problem = nil
                case .failed: self?.browser = nil
                default: break
                }
            }
        }
        b.start(queue: .main)
        browser = b
    }

    private func found(_ results: Set<NWBrowser.Result>) {
        endpoints = [:]
        for r in results { if case .service(let name, _, _, _) = r.endpoint { endpoints[name] = r.endpoint } }
        tvNames = endpoints.keys.sorted()
        connectIfPossible()
    }

    private func beat() {
        if browser == nil { startBrowsing() }
        guard let link else { connectIfPossible(); return }
        link.send(PhoneMessage.status(motion.state, headphonesAreOutput: motion.headphonesAreOutput))
        if let name = motion.playerName { link.send(PhoneMessage.player(name: name)) }
    }

    private func connectIfPossible() {
        guard link == nil, let name = chosen, let endpoint = endpoints[name] else { return }
        let l = LinkConnection(NWConnection(to: endpoint, using: LinkConnection.parameters))
        link = l
        phase = .connecting(name)
        l.onReady = { [weak l] in
            l?.send(PhoneMessage.hello(version: LinkProtocol.version, name: UIDevice.current.name))
        }
        l.onMessage = { [weak self] data in
            if let m = try? JSONDecoder().decode(TVMessage.self, from: data) { self?.handle(m, from: name) }
        }
        l.onClosed = { [weak self] in self?.drop() }
        l.start()
    }

    private func drop() {
        link?.close()
        link = nil
        activity = .menu
        sound.stop()
        phase = chosen.map { .connecting($0) } ?? .searching
    }

    private func handle(_ message: TVMessage, from name: String) {
        switch message {
        case .welcome:
            phase = .connected(name)
            rememberedTV = name
        case .refused(let why):
            chosen = nil
            problem = why == .busy ? "Another iPhone is already playing on \(name)."
                                   : "Update Head Goal on both your iPhone and \(name)."
            drop()
        case .activity(let a): activity = a
        case .effect(let e): sound.play(e)
        case .ball(let azimuth, let distance, let progress): sound.moveBall(azimuth: azimuth, distance: distance, progress: progress)
        case .stopBall: sound.stopBall()
        case .gap(let azimuth, let isFacing): sound.ringGap(azimuth: azimuth, isFacing: isFacing)
        case .say(let text): sound.say(text)
        case .silence: sound.stop()
        case .feedback(let kind): FeedbackService.shared.play(kind)
        }
    }
}
