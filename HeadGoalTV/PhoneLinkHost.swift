import Foundation
import Network

/// Apple TV side of the link: advertises this TV and accepts one iPhone at a time.
@MainActor
final class PhoneLinkHost: ObservableObject {
    @Published private(set) var phoneName: String?
    /// What the iPhone says about its AirPods.
    @Published private(set) var phoneState: ConnectionState = .idle
    /// The name people see on their iPhone.
    @Published private(set) var tvName: String?

    let motion = RemoteHeadMotionService()
    var onRecentre: (() -> Void)?
    var onTogglePause: (() -> Void)?

    private var listener: NWListener?
    private var phone: LinkConnection?
    /// Connections that haven't introduced themselves yet.
    private var strangers: [ObjectIdentifier: LinkConnection] = [:]
    private var activity: TVMessage.Activity = .menu
    private var lastHeard = Date()
    private var watchdog: Task<Void, Never>?
    private let silenceLimit: TimeInterval = 3

    func start() {
        guard watchdog == nil else { return }
        listen()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                if self.listener == nil { self.listen() }
                if self.phone != nil, Date().timeIntervalSince(self.lastHeard) > self.silenceLimit { self.dropPhone() }
            }
        }
    }

    func stop() {
        watchdog?.cancel()
        watchdog = nil
        listener?.cancel()
        listener = nil
        strangers.values.forEach { $0.close() }
        strangers = [:]
        dropPhone()
    }

    func send(_ message: TVMessage, canDrop: Bool = false) { phone?.send(message, canDrop: canDrop) }

    func show(_ activity: TVMessage.Activity) {
        guard activity != self.activity else { return }
        self.activity = activity
        send(.activity(activity))
    }

    private func listen() {
        guard let l = try? NWListener(using: LinkConnection.parameters) else { return }
        // No name given, so the system uses the one the owner gave this Apple TV.
        l.service = NWListener.Service(type: LinkProtocol.serviceType)
        l.serviceRegistrationUpdateHandler = { [weak self] change in
            MainActor.assumeIsolated {
                if case .add(.service(let name, _, _, _)) = change { self?.tvName = name }
            }
        }
        l.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated { if case .failed = state { self?.listener = nil } }
        }
        l.newConnectionHandler = { [weak self] c in
            MainActor.assumeIsolated { self?.greet(LinkConnection(c)) }
        }
        l.start(queue: .main)
        listener = l
    }

    private func greet(_ link: LinkConnection) {
        let id = ObjectIdentifier(link)
        guard strangers.count < 4 else { link.close(); return }
        strangers[id] = link
        link.onClosed = { [weak self] in self?.strangers[id] = nil }
        link.onMessage = { [weak self, weak link] data in
            guard let self, let link else { return }
            self.strangers[id] = nil
            guard case .hello(let version, let name)? = try? JSONDecoder().decode(PhoneMessage.self, from: data) else { link.close(); return }
            guard version == LinkProtocol.version else { link.close(after: TVMessage.refused(.versionMismatch)); return }
            guard self.phone == nil else { link.close(after: TVMessage.refused(.busy)); return }
            self.accept(link, name: name)
        }
        link.start()
    }

    private func accept(_ link: LinkConnection, name: String) {
        phone = link
        phoneName = String(name.prefix(40))
        lastHeard = Date()
        link.onClosed = { [weak self] in self?.dropPhone() }
        link.onMessage = { [weak self] data in
            if let m = try? JSONDecoder().decode(PhoneMessage.self, from: data) { self?.handle(m) }
        }
        send(.welcome)
        send(.activity(activity))
    }

    private func dropPhone() {
        guard let phone else { return }
        self.phone = nil
        phone.close()
        phoneName = nil
        phoneState = .idle
        motion.disconnected()
    }

    private func handle(_ message: PhoneMessage) {
        lastHeard = Date()
        switch message {
        case .hello: break
        case .status(let state, let headphonesAreOutput):
            if phoneState != state { phoneState = state }
            motion.updated(state, headphonesAreOutput: headphonesAreOutput)
        case .pose(let pose): motion.received(pose)
        case .player(let name): motion.playerName = JerseyName.clean(name)
        case .recentre: onRecentre?()
        case .togglePause: onTogglePause?()
        }
    }
}
