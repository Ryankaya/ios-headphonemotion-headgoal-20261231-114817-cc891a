import Foundation
import QuartzCore

/// Stadium sounds come from the TV. Anything that guides the player goes to their AirPods, through the iPhone.
@MainActor
final class TVSound: GameSound {
    var isEnabled = true {
        didSet { if !isEnabled { stopBall() } }
    }
    private let host: PhoneLinkHost
    private let stadium = SoundService()
    private var ballIsMoving = false
    private var lastMove = 0.0

    init(host: PhoneLinkHost) { self.host = host }

    func play(_ effect: SoundEffect) {
        guard isEnabled else { return }
        switch effect {
        case .cheer, .groan, .whistle: stadium.play(effect)
        case .tick, .contact, .header, .gap, .gapFound: host.send(.effect(effect))
        }
    }

    func moveBall(azimuth: Double, distance: Double, progress: Double) {
        // 30 updates a second sound smooth and keep the network clear for head movement.
        guard isEnabled, CACurrentMediaTime() - lastMove > 0.03 else { return }
        lastMove = CACurrentMediaTime()
        ballIsMoving = true
        host.send(.ball(azimuth: azimuth, distance: distance, progress: progress), canDrop: true)
    }

    func stopBall() {
        guard ballIsMoving else { return }
        ballIsMoving = false
        host.send(.stopBall)
    }

    func ringGap(azimuth: Double, isFacing: Bool) {
        if isEnabled { host.send(.gap(azimuth: azimuth, isFacing: isFacing)) }
    }

    func say(_ text: String) { host.send(.say(text)) }

    func stop() {
        ballIsMoving = false
        stadium.stop()
        host.send(.silence)
    }
}
