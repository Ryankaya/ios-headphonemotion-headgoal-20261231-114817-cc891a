import Foundation

/// Recognises a nod at its start, so it can be used for timing.
/// Works on a quick pitch change in either direction, so it doesn't depend on the sensor's sign.
struct HeaderDetector {
    struct Nod: Equatable {
        /// Yaw just before the nod began.
        var yaw: Double
        /// Fastest pitch speed while it began, rad/s.
        var speed: Double
        /// Extra seconds the nod took to reach the game.
        var lateness = 0.0
    }

    private struct Sample { let t, pitch, yaw: Double }

    var window = 0.3
    var threshold = 0.16          // rad (~9°)
    private var samples: [Sample] = []
    private var lastFire = -Double.infinity
    private var armed = true

    mutating func reset() { samples.removeAll(); armed = true }

    mutating func ingest(_ pose: HeadPose) -> Nod? {
        samples.append(Sample(t: pose.time, pitch: pose.pitch, yaw: pose.yaw))
        samples.removeAll { pose.time - $0.t > window }

        if !armed {
            // The head must settle after a nod, otherwise coming back up would count again.
            let recent = samples.filter { pose.time - $0.t <= 0.16 }.map(\.pitch)
            if pose.time - lastFire > 0.5, let lo = recent.min(), let hi = recent.max(), hi - lo < 0.05 {
                armed = true
                samples = samples.suffix(1)
            }
            return nil
        }
        guard let start = samples.max(by: { abs(pose.pitch - $0.pitch) < abs(pose.pitch - $1.pitch) }) else { return nil }
        let pitchChange = abs(pose.pitch - start.pitch)
        guard pitchChange >= threshold, abs(HeadPose.wrap(pose.yaw - start.yaw)) < pitchChange else { return nil }
        lastFire = pose.time
        armed = false
        let speed = zip(samples, samples.dropFirst()).map { abs($1.pitch - $0.pitch) / max($1.t - $0.t, 0.01) }.max() ?? 0
        return Nod(yaw: start.yaw, speed: speed, lateness: pose.lateness)
    }
}
