import Foundation

enum SoundEffect: String, Codable, CaseIterable { case tick, contact, header, cheer, groan, whistle, gap, gapFound }

/// Where the game's sound goes: this device, or an iPhone's AirPods.
@MainActor
protocol GameSound: AnyObject {
    var isEnabled: Bool { get set }
    func play(_ effect: SoundEffect)
    func moveBall(azimuth: Double, distance: Double, progress: Double)
    func stopBall()
    func ringGap(azimuth: Double, isFacing: Bool)
    func say(_ text: String)
    func stop()
}
