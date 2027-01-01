import Foundation
import Network

/// A TCP connection carrying length-prefixed JSON messages.
@MainActor
final class LinkConnection {
    var onReady: (() -> Void)?
    var onMessage: ((Data) -> Void)?
    /// Called once, unless `close()` was called first.
    var onClosed: (() -> Void)?

    private let connection: NWConnection
    private var unsent = 0
    private var isClosed = false

    /// Small messages must leave immediately: a delayed nod is a missed header.
    static var parameters: NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 5
        let p = NWParameters(tls: nil, tcp: tcp)
        p.serviceClass = .interactiveVideo
        return p
    }

    init(_ connection: NWConnection) { self.connection = connection }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    self?.onReady?()
                    self?.receiveLength()
                case .failed, .cancelled: self?.finish()
                case .waiting: self?.finish()   // the caller decides when to try again
                default: break
                }
            }
        }
        connection.start(queue: .main)
    }

    /// `canDrop` messages are skipped when the network is behind; a newer one will follow.
    func send<T: Encodable>(_ message: T, canDrop: Bool = false) {
        guard !isClosed, !(canDrop && unsent > 8), let body = try? JSONEncoder().encode(message) else { return }
        var packet = withUnsafeBytes(of: UInt32(body.count).bigEndian) { Data($0) }
        packet.append(body)
        unsent += 1
        connection.send(content: packet, completion: .contentProcessed { [weak self] error in
            MainActor.assumeIsolated {
                self?.unsent -= 1
                if error != nil { self?.finish() }
            }
        })
    }

    func close() {
        onClosed = nil
        finish()
    }

    /// Sends one last message before closing.
    func close(after message: some Encodable) {
        send(message)
        Task { [self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            close()
        }
    }

    private func finish() {
        guard !isClosed else { return }
        isClosed = true
        connection.stateUpdateHandler = nil
        connection.cancel()
        onClosed?()
        onClosed = nil
    }

    private func receiveLength() {
        receive(4) { [weak self] data in
            let length = data.reduce(0) { $0 << 8 | Int($1) }
            guard length > 0, length <= LinkProtocol.maxMessageSize else { self?.finish(); return }
            self?.receive(length) { body in
                self?.onMessage?(body)
                self?.receiveLength()
            }
        }
    }

    private func receive(_ count: Int, then handle: @escaping @MainActor (Data) -> Void) {
        guard !isClosed else { return }
        connection.receive(minimumIncompleteLength: count, maximumLength: count) { [weak self] data, _, _, _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                if let data, data.count == count { handle(data) } else { self.finish() }
            }
        }
    }
}
