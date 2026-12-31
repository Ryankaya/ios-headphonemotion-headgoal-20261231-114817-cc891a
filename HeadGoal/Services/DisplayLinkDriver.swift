import QuartzCore

/// Calls `onFrame` once per display refresh with a clamped delta time.
@MainActor
final class DisplayLinkDriver: NSObject {
    var onFrame: (@MainActor (TimeInterval) -> Void)?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0

    func start() {
        guard link == nil else { return }
        last = 0
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ l: CADisplayLink) {
        let dt = last == 0 ? 0 : min(l.timestamp - last, 0.05)
        last = l.timestamp
        onFrame?(dt)
    }
}
