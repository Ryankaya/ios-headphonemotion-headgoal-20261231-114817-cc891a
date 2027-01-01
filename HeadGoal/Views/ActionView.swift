import SwiftUI

/// Everything that moves: keeper, defenders, ball, aim, timing rings and the player.
struct ActionView: View {
    @ObservedObject var scene: SceneState
    let weather: Weather
    var showsAim = true
    var showsOpponents = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { ctx, size in
            let g = PitchGeometry(size: size)
            let s = scene.snapshot
            if s.phase == .feedback, s.result?.kind == .goal, !reduceMotion {
                let shake = max(0, 0.35 - s.feedbackTime) * 16
                ctx.translateBy(x: sin(s.feedbackTime * 70) * shake, y: cos(s.feedbackTime * 60) * shake)
            }
            if let b = s.bonus, showsOpponents { drawStar(ctx, g, b) }
            let ballIsInGoal = s.phase == .feedback && s.result?.kind == .goal
            if ballIsInGoal { drawBall(ctx, g, s) }
            if showsOpponents {
                drawKeeper(ctx, g, s)
                for d in s.defenders { drawDefender(ctx, g, d) }
            }
            if showsAim, s.phase == .idle || s.phase == .crossing { drawAim(ctx, g) }
            if s.phase == .crossing { drawRings(ctx, g, s) }
            drawPlayer(ctx, g)
            if !ballIsInGoal { drawBall(ctx, g, s) }
            if weather == .rain, !reduceMotion { drawRain(ctx, g, s) }
            if ballIsInGoal, !reduceMotion { drawConfetti(ctx, g, s.feedbackTime) }
        }
        .accessibilityHidden(true)
    }

    // MARK: Aim and timing

    private func drawAim(_ ctx: GraphicsContext, _ g: PitchGeometry) {
        let color: Color = showsOpponents ? statusColor : Theme.lime
        let target = CGPoint(x: g.x(scene.aim), y: g.y(0.5))
        var path = Path()
        path.move(to: CGPoint(x: g.contact.x, y: g.contact.y - g.ringRadius * 1.2))
        path.addLine(to: target)
        ctx.stroke(path, with: .linearGradient(Gradient(colors: [color.opacity(0.05), color.opacity(0.8)]), startPoint: g.contact, endPoint: target),
                   style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [3, 11]))
        let r = g.far * 0.055
        let circle = Path(ellipseIn: CGRect(x: target.x - r, y: target.y - r, width: r * 2, height: r * 2))
        ctx.fill(circle, with: .color(color.opacity(0.25)))
        ctx.stroke(circle, with: .color(color), lineWidth: 4)
        var symbol = Path()
        let k = r * 0.42
        if color == Theme.coral {   // shape as well as colour, for colour-blind players
            symbol.move(to: CGPoint(x: target.x - k, y: target.y - k)); symbol.addLine(to: CGPoint(x: target.x + k, y: target.y + k))
            symbol.move(to: CGPoint(x: target.x + k, y: target.y - k)); symbol.addLine(to: CGPoint(x: target.x - k, y: target.y + k))
        } else {
            symbol.move(to: CGPoint(x: target.x - k, y: target.y)); symbol.addLine(to: CGPoint(x: target.x - k * 0.2, y: target.y + k * 0.8))
            symbol.addLine(to: CGPoint(x: target.x + k, y: target.y - k * 0.8))
        }
        ctx.stroke(symbol, with: .color(color), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
    }

    private var statusColor: Color { scene.aimStatus == .open ? Theme.lime : Theme.coral }

    private func drawRings(_ ctx: GraphicsContext, _ g: PitchGeometry, _ s: GameSnapshot) {
        let t = s.timeToContact
        let c = g.contact, r = g.ringRadius
        let isNow = s.isHeld || abs(t) <= GameRules.goodWindow
        let isPerfect = s.isHeld || abs(t) <= GameRules.perfectWindow
        let color: Color = isPerfect ? Theme.lime : isNow ? Theme.gold : .white
        if isNow { ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(0.28))) }
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color), lineWidth: isNow ? 6 : 3)
        // The outer ring closes on the inner one and meets it exactly at contact.
        if t > 0, t < 1.6 {
            let R = r * (1 + t * 1.7)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: R * 2, height: R * 2)),
                       with: .color(color.opacity(1 - t / 1.8)), lineWidth: 4)
        }
        if isNow {
            ctx.draw(Text("NOD!").font(Theme.display(g.unit * 0.085)).foregroundColor(color), at: CGPoint(x: c.x + g.unit * 0.25, y: c.y))
        }
    }

    // MARK: Ball

    private func ballState(_ g: PitchGeometry, _ s: GameSnapshot) -> (point: CGPoint, radius: Double, spin: Double)? {
        let near = g.unit * 0.062, far = g.far * 0.026
        switch s.phase {
        case .idle: return nil
        case .crossing: return crossing(g, s, near)
        case .shot:
            let q = s.shotProgress
            let end = CGPoint(x: g.x(s.target), y: g.y(s.grade == .perfect ? 0.78 : 0.5))
            return (CGPoint(x: g.contact.x + (end.x - g.contact.x) * q,
                            y: g.contact.y + (end.y - g.contact.y) * q - sin(q * .pi) * g.unit * 0.05), near + (far - near) * q, q * 9)
        case .feedback:
            let t = s.feedbackTime
            let x = g.x(s.target), top = s.grade == .perfect ? 0.78 : 0.5
            switch s.result?.kind {
            case .goal: return (CGPoint(x: x, y: g.y(max(0.08, top - 2.2 * t * t))), far, 9)
            case .saved, .blocked:
                let away = s.target >= s.keeper ? 1.0 : -1.0
                return (CGPoint(x: x + away * t * g.unit * 0.3, y: min(g.y(top) + t * t * g.unit * 0.55, g.goalBottom + g.unit * 0.2)), far * (1 + t * 0.5), 9 + t * 8)
            case .wide: return (CGPoint(x: x + (x - g.midX) * t * 0.5, y: g.y(top) - t * g.unit * 0.05), far * max(0.4, 1 - t * 0.5), 9)
            default: return crossing(g, s, near)
            }
        }
    }

    private func crossing(_ g: PitchGeometry, _ s: GameSnapshot, _ near: Double) -> (CGPoint, Double, Double) {
        let p = s.crossProgress
        let start = CGPoint(x: g.midX + s.side * (g.w * 0.5 + 30), y: g.goalBottom + g.unit * 0.05)
        let arc = 4 * p * (1 - p)
        // Wind bends the flight but always returns the ball to the contact point.
        let bend = s.curve * sin(p * .pi * 2) * g.unit * 0.16
        return (CGPoint(x: start.x + (g.contact.x - start.x) * p, y: start.y + (g.contact.y - start.y) * p - arc * g.unit * 0.30 + bend),
                near * (0.35 + 0.65 * p), p * 14 * -s.side)
    }

    private func drawBall(_ ctx: GraphicsContext, _ g: PitchGeometry, _ s: GameSnapshot) {
        guard let (p, r, spin) = ballState(g, s) else { return }
        if s.phase == .shot {   // comet trail
            let hot = s.grade == .perfect
            let trail: Color = s.isPower ? Theme.coral : hot ? Theme.gold : .white
            for i in 1...(s.isPower ? 11 : 7) {
                var past = s
                past.shotProgress = max(0, s.shotProgress - Double(i) * 0.05)
                guard let (q, qr, _) = ballState(g, past) else { continue }
                let tr = qr * (1 - Double(i) * 0.09)
                ctx.fill(Path(ellipseIn: CGRect(x: q.x - tr, y: q.y - tr, width: tr * 2, height: tr * 2)),
                         with: .color(trail.opacity(s.isPower ? 0.6 - Double(i) * 0.05 : 0.42 - Double(i) * 0.055)))
            }
        }
        var b = ctx
        b.translateBy(x: p.x, y: p.y)
        b.rotate(by: .radians(spin))
        let circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        b.fill(circle, with: .color(.white))
        b.clip(to: circle)
        b.fill(pentagon(.zero, r * 0.38), with: .color(Theme.ink))
        for i in 0..<5 {
            let a = Double(i) / 5 * 2 * .pi - .pi / 2
            b.fill(pentagon(CGPoint(x: cos(a) * r * 0.95, y: sin(a) * r * 0.95), r * 0.34), with: .color(Theme.ink))
            var seam = Path(); seam.move(to: CGPoint(x: cos(a) * r * 0.36, y: sin(a) * r * 0.36)); seam.addLine(to: CGPoint(x: cos(a) * r * 0.7, y: sin(a) * r * 0.7))
            b.stroke(seam, with: .color(Theme.ink.opacity(0.6)), lineWidth: 1)
        }
        ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.black.opacity(0.35)), lineWidth: 1)
    }

    private func pentagon(_ c: CGPoint, _ r: Double) -> Path {
        Path { p in
            for i in 0..<5 {
                let a = Double(i) / 5 * 2 * .pi - .pi / 2
                let q = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
                i == 0 ? p.move(to: q) : p.addLine(to: q)
            }
            p.closeSubpath()
        }
    }

    // MARK: People

    private func drawKeeper(_ ctx: GraphicsContext, _ g: PitchGeometry, _ s: GameSnapshot) {
        let amount = s.phase == .shot ? min(1, s.shotProgress * 1.15) : s.phase == .feedback ? 1 : 0
        let lean = max(-1, min(1, s.dive / 0.3)) * amount
        // The lean carries the upper body, so the feet travel less than the hands.
        figure(ctx, at: CGPoint(x: g.x(s.keeper + s.dive * amount) - lean * g.far * 0.09, y: g.goalBottom + 3 - abs(lean) * g.far * 0.05),
               height: g.far * 0.23, lean: lean * 1.15, shirt: Theme.gold, shorts: Theme.ink, armsUp: true)
    }

    private func drawDefender(_ ctx: GraphicsContext, _ g: PitchGeometry, _ u: Double) {
        figure(ctx, at: CGPoint(x: g.x(u), y: g.goalBottom + g.unit * 0.055), height: g.far * 0.25, lean: 0,
               shirt: Theme.coral, shorts: .white, armsUp: false)
    }

    private func figure(_ base: GraphicsContext, at foot: CGPoint, height h: Double, lean: Double, shirt: Color, shorts: Color, armsUp: Bool) {
        base.fill(Path(ellipseIn: CGRect(x: foot.x - h * 0.24, y: foot.y - h * 0.04, width: h * 0.48, height: h * 0.09)), with: .color(.black.opacity(0.35)))
        var c = base
        c.translateBy(x: foot.x, y: foot.y)
        c.rotate(by: .radians(lean))
        let skin = Color(red: 0.87, green: 0.66, blue: 0.51)
        func limb(_ a: CGPoint, _ b: CGPoint, _ width: Double, _ color: Color) {
            var p = Path(); p.move(to: CGPoint(x: a.x * h, y: a.y * h)); p.addLine(to: CGPoint(x: b.x * h, y: b.y * h))
            c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width * h, lineCap: .round))
        }
        for side in [-1.0, 1.0] {
            limb(CGPoint(x: side * 0.07, y: -0.40), CGPoint(x: side * 0.12, y: -0.04), 0.09, skin)
            limb(CGPoint(x: side * 0.115, y: -0.16), CGPoint(x: side * 0.12, y: -0.04), 0.10, shirt)
            let hand = armsUp ? CGPoint(x: side * 0.31, y: -0.88) : CGPoint(x: side * 0.20, y: -0.42)
            limb(CGPoint(x: side * 0.14, y: -0.70), hand, 0.085, shirt)
            c.fill(Path(ellipseIn: CGRect(x: (hand.x - 0.065) * h, y: (hand.y - 0.065) * h, width: 0.13 * h, height: 0.13 * h)), with: .color(armsUp ? .white : skin))
        }
        c.fill(Path(roundedRect: CGRect(x: -0.14 * h, y: -0.48 * h, width: 0.28 * h, height: 0.17 * h), cornerRadius: h * 0.04), with: .color(shorts))
        c.fill(Path(roundedRect: CGRect(x: -0.165 * h, y: -0.77 * h, width: 0.33 * h, height: 0.33 * h), cornerRadius: h * 0.08), with: .color(shirt))
        c.fill(Path(ellipseIn: CGRect(x: -0.095 * h, y: -0.99 * h, width: 0.19 * h, height: 0.21 * h)), with: .color(skin))
        c.fill(Path(ellipseIn: CGRect(x: -0.10 * h, y: -1.01 * h, width: 0.20 * h, height: 0.11 * h)), with: .color(Color(red: 0.2, green: 0.13, blue: 0.1)))
    }

    /// The player seen from behind. Their head copies the real one, which is what explains the controls.
    private func drawPlayer(_ ctx: GraphicsContext, _ g: PitchGeometry) {
        let r = g.unit * 0.115
        let nod = sin(scene.nod * .pi)
        let head = CGPoint(x: g.head.x + scene.aim * r * 0.22, y: g.head.y - nod * r * 0.55)
        let skin = Color(red: 0.80, green: 0.58, blue: 0.44)
        let hair = Color(red: 0.17, green: 0.11, blue: 0.09)
        let top = g.head.y + r * 1.05

        var body = Path()
        body.move(to: CGPoint(x: g.midX - r * 0.6, y: top))
        body.addQuadCurve(to: CGPoint(x: g.midX - r * 2.3, y: top + r * 1.2), control: CGPoint(x: g.midX - r * 2.0, y: top + r * 0.15))
        body.addLine(to: CGPoint(x: g.midX - r * 2.6, y: g.h)); body.addLine(to: CGPoint(x: g.midX + r * 2.6, y: g.h))
        body.addLine(to: CGPoint(x: g.midX + r * 2.3, y: top + r * 1.2))
        body.addQuadCurve(to: CGPoint(x: g.midX + r * 0.6, y: top), control: CGPoint(x: g.midX + r * 2.0, y: top + r * 0.15))
        body.closeSubpath()
        ctx.fill(body, with: .linearGradient(Gradient(colors: [Theme.lime, Color(red: 0.45, green: 0.75, blue: 0.15)]),
                                             startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: g.h)))
        let name = scene.playerName
        ctx.draw(Text("10").font(Theme.display(r * 1.5)).foregroundColor(Theme.ink), at: CGPoint(x: g.midX, y: top + r * (name == nil ? 1.35 : 1.85)))
        if let name {
            let letters = Text(name).font(Theme.display(r * min(0.56, 4.2 / Double(max(name.count, 1))))).foregroundColor(Theme.ink)
            ctx.draw(letters, at: CGPoint(x: g.midX, y: top + r * 0.92))
        }

        var neck = Path(); neck.move(to: CGPoint(x: g.midX, y: top + r * 0.1)); neck.addLine(to: head)
        ctx.stroke(neck, with: .color(skin), style: StrokeStyle(lineWidth: r * 0.85, lineCap: .round))
        // Turning the head slides the ears round and brings one cheek into view.
        for side in [-1.0, 1.0] {
            let ear = CGPoint(x: head.x + side * r * 0.93 - scene.aim * r * 0.35, y: head.y + r * 0.12)
            ctx.fill(Path(ellipseIn: CGRect(x: ear.x - r * 0.17, y: ear.y - r * 0.25, width: r * 0.34, height: r * 0.5)), with: .color(skin))
            ctx.fill(Path(roundedRect: CGRect(x: ear.x - r * 0.07, y: ear.y, width: r * 0.14, height: r * 0.42), cornerRadius: r * 0.07), with: .color(.white))
        }
        let skull = Path(ellipseIn: CGRect(x: head.x - r * 0.92, y: head.y - r * 1.08, width: r * 1.84, height: r * 2.1))
        ctx.fill(skull, with: .color(skin))
        var h = ctx
        h.clip(to: skull)
        h.fill(Path(ellipseIn: CGRect(x: head.x - r * 1.15 - scene.aim * r * 0.55, y: head.y - r * 1.35, width: r * 2.3, height: r * 2.0)), with: .color(hair))
    }

    // MARK: Effects

    private func drawStar(_ ctx: GraphicsContext, _ g: PitchGeometry, _ u: Double) {
        ctx.draw(Text(Image(systemName: "star.fill")).font(.system(size: g.far * 0.11)).foregroundColor(Theme.gold), at: CGPoint(x: g.x(u), y: g.y(0.5)))
    }

    private func drawRain(_ ctx: GraphicsContext, _ g: PitchGeometry, _ s: GameSnapshot) {
        let clock = Date().timeIntervalSinceReferenceDate
        var path = Path()
        for i in 0..<70 {
            let seed = Double(i) * 0.61803
            let x = (seed - floor(seed)) * (g.w + 80)
            let fall = clock * (1.1 + Double(i % 5) * 0.12) + Double(i) * 0.37
            let y = (fall - floor(fall)) * (g.h + 40) - 20
            path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x - 5, y: y + 20))
        }
        ctx.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: 1.5)
    }

    private func drawConfetti(_ ctx: GraphicsContext, _ g: PitchGeometry, _ t: Double) {
        let colors = [Theme.lime, Theme.gold, .white, Theme.coral]
        for i in 0..<60 {
            let a = Double(i) * 2.399, speed = 0.35 + Double((i * 37) % 100) / 130
            let x = g.x(scene.snapshot.target) + cos(a) * speed * g.unit * t
            let y = g.y(0.6) + sin(a) * speed * g.unit * t * 0.7 + t * t * g.unit * 0.35
            var c = ctx
            c.opacity = max(0, 1 - t / 1.4)
            c.translateBy(x: x, y: y)
            c.rotate(by: .radians(a + t * 9))
            c.fill(Path(CGRect(x: -4, y: -2.5, width: 8, height: 5)), with: .color(colors[i % 4]))
        }
    }
}
