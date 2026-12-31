import AVFoundation

/// Short synthesised effects, including the count-in that helps the player time a nod by ear.
@MainActor
final class SoundService {
    enum Effect: CaseIterable { case tick, contact, header, cheer, groan, whistle }

    var isEnabled = true
    private let engine = AVAudioEngine()
    private let players = (0..<4).map { _ in AVAudioPlayerNode() }
    private var next = 0
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]

    init() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else { return }
        for p in players {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
        }
        for e in Effect.allCases { buffers[e] = Self.render(e, format) }
    }

    func play(_ effect: Effect) {
        guard isEnabled, let buffer = buffers[effect] else { return }
        // The engine stops itself whenever the audio route changes.
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let player = players[next]
        next = (next + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    func stop() { engine.pause() }

    private static func render(_ effect: Effect, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let length: Double
        switch effect {
        case .tick, .contact: length = 0.09
        case .header: length = 0.18
        case .cheer: length = 1.5
        case .groan: length = 0.7
        case .whistle: length = 0.55
        }
        let count = AVAudioFrameCount(length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = count
        var low = 0.0
        for i in 0..<Int(count) {
            let t = Double(i) / rate, x = t / length
            let noise = Double.random(in: -1...1)
            func tone(_ f: Double) -> Double { sin(2 * .pi * f * t) }
            let v: Double
            switch effect {
            case .tick: v = tone(880) * exp(-t * 60) * 0.35
            case .contact: v = tone(1320) * exp(-t * 45) * 0.45
            case .header: v = (tone(150 - 300 * t) + noise * 0.3 * exp(-t * 80)) * exp(-t * 24) * 0.8
            case .cheer:
                low += (noise - low) * 0.18
                v = low * sin(.pi * pow(x, 0.45)) * 0.9
            case .groan:
                low += (noise - low) * 0.05
                v = low * sin(.pi * x) * 1.3
            case .whistle: v = sin(2 * .pi * 2300 * t + 5 * sin(2 * .pi * 32 * t)) * min(1, (1 - x) * 8) * min(1, x * 20) * 0.22
            }
            out[i] = Float(max(-1, min(1, v)))
        }
        return buffer
    }
}
