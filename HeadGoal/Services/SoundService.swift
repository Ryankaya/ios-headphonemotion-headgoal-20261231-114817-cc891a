import AVFoundation

/// Synthesised effects, 3D positioned sounds for the ball and the gap, and spoken results.
@MainActor
final class SoundService {
    enum Effect: CaseIterable { case tick, contact, header, cheer, groan, whistle, gap, gapFound }

    var isEnabled = true
    private let engine = AVAudioEngine()
    private let players = (0..<4).map { _ in AVAudioPlayerNode() }
    private var next = 0
    private let space = AVAudioEnvironmentNode()
    private let ballPlayer = AVAudioPlayerNode()
    private let gapPlayer = AVAudioPlayerNode()
    private var ballLoop: AVAudioPCMBuffer?
    private let speaker = AVSpeechSynthesizer()
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]

    init() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else { return }
        for p in players {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
        }
        engine.attach(space)
        engine.connect(space, to: engine.mainMixerNode, format: nil)
        for p in [ballPlayer, gapPlayer] {
            engine.attach(p)
            engine.connect(p, to: space, format: format)
            p.renderingAlgorithm = .HRTFHQ
        }
        ballLoop = Self.renderBallLoop(format)
        for e in Effect.allCases { buffers[e] = Self.render(e, format) }
    }

    func play(_ effect: Effect) {
        guard isEnabled, let buffer = buffers[effect] else { return }
        guard startEngine() else { return }
        let player = players[next]
        next = (next + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    /// Moves the ball's sound. `azimuth` is relative to where the player is facing; positive is right.
    func moveBall(azimuth: Double, distance: Double, progress: Double) {
        guard isEnabled, let ballLoop, startEngine() else { return }
        ballPlayer.position = Self.position(azimuth: azimuth, distance: distance)
        ballPlayer.rate = Float(min(max(0.75 + 0.6 * progress, 0.5), 2))
        if !ballPlayer.isPlaying {
            ballPlayer.scheduleBuffer(ballLoop, at: nil, options: [.loops, .interrupts])
            ballPlayer.play()
        }
    }

    func stopBall() { if ballPlayer.isPlaying { ballPlayer.stop() } }

    /// One bell from the direction of the gap in the goal.
    func ringGap(azimuth: Double, isFacing: Bool) {
        guard isEnabled, let buffer = buffers[isFacing ? .gapFound : .gap], startEngine() else { return }
        gapPlayer.position = Self.position(azimuth: azimuth, distance: 1)
        gapPlayer.scheduleBuffer(buffer, at: nil, options: .interrupts)
        gapPlayer.play()
    }

    func say(_ text: String) {
        speaker.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.rate = 0.54
        speaker.speak(u)
    }

    func stop() {
        stopBall()
        speaker.stopSpeaking(at: .immediate)
        engine.pause()
    }

    /// The listener faces -z with +x to the right.
    static func position(azimuth: Double, distance: Double) -> AVAudio3DPoint {
        AVAudio3DPoint(x: Float(sin(azimuth) * distance), y: 0, z: Float(-cos(azimuth) * distance))
    }

    /// The engine stops itself, and its players, whenever the audio route changes.
    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        do { try engine.start() } catch { return false }
        ballPlayer.stop()
        return true
    }

    /// A fluttering rush of air. Every component repeats exactly once a second, so it loops cleanly.
    private static func renderBallLoop(_ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let count = Int(format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        let partials = (0..<40).map { _ in (Double(Int.random(in: 300...3200)), Double.random(in: 0..<(2 * .pi))) }
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            var v = 0.0
            for (f, phase) in partials { v += sin(2 * .pi * f * t + phase) }
            let flutter = 0.6 + 0.4 * sin(2 * .pi * 9 * t)
            out[i] = Float((v / 40 * 1.6 + sin(2 * .pi * 210 * t) * 0.18) * flutter * 0.8)
        }
        return buffer
    }

    private static func render(_ effect: Effect, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let length: Double
        switch effect {
        case .tick, .contact: length = 0.09
        case .header: length = 0.18
        case .cheer: length = 1.5
        case .groan: length = 0.7
        case .whistle: length = 0.55
        case .gap, .gapFound: length = 0.2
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
            case .gap: v = (tone(660) + 0.5 * tone(1980)) * exp(-t * 22) * 0.4
            case .gapFound: v = (tone(990) + 0.5 * tone(2970)) * exp(-t * 22) * 0.45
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
