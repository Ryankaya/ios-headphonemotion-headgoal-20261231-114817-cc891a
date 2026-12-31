import SwiftUI

/// Draws the pitch, goal, keeper, ball and aim marker from a snapshot. Rendering only.
struct FieldView: View {
    let snapshot: GameSnapshot
    let aim: Double
    let config = GameConfig()

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

            // Pitch stripes
            for i in 0..<12 {
                let r = CGRect(x: 0, y: h * Double(i) / 12, width: w, height: h / 12 + 1)
                ctx.fill(Path(r), with: .color(i % 2 == 0 ? Color(red: 0.12, green: 0.45, blue: 0.20) : Color(red: 0.14, green: 0.50, blue: 0.23)))
            }

            // Goal: frame, net, posts
            let goalLeft = 0.5 - config.postHalfWidth, goalRight = 0.5 + config.postHalfWidth
            let goalRect = CGRect(x: goalLeft * w, y: (config.goalY - 0.08) * h, width: (goalRight - goalLeft) * w, height: 0.08 * h)
            ctx.fill(Path(goalRect), with: .color(.black.opacity(0.35)))
            var net = Path()
            var x = goalRect.minX
            while x <= goalRect.maxX { net.move(to: CGPoint(x: x, y: goalRect.minY)); net.addLine(to: CGPoint(x: x, y: goalRect.maxY)); x += 14 }
            var y = goalRect.minY
            while y <= goalRect.maxY { net.move(to: CGPoint(x: goalRect.minX, y: y)); net.addLine(to: CGPoint(x: goalRect.maxX, y: y)); y += 14 }
            ctx.stroke(net, with: .color(.white.opacity(0.25)), lineWidth: 1)
            var frame = Path()
            frame.move(to: CGPoint(x: goalRect.minX, y: goalRect.maxY))
            frame.addLine(to: CGPoint(x: goalRect.minX, y: goalRect.minY))
            frame.addLine(to: CGPoint(x: goalRect.maxX, y: goalRect.minY))
            frame.addLine(to: CGPoint(x: goalRect.maxX, y: goalRect.maxY))
            ctx.stroke(frame, with: .color(.white), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

            // Goalkeeper
            let kw = config.keeperHalfWidth * 2 * w
            let keeper = CGRect(x: snapshot.keeperX * w - kw / 2, y: goalRect.maxY - 0.075 * h, width: kw, height: 0.07 * h)
            ctx.fill(Path(roundedRect: keeper, cornerRadius: 8), with: .color(.yellow))
            ctx.fill(Path(ellipseIn: CGRect(x: keeper.midX - 9, y: keeper.minY - 14, width: 18, height: 18)), with: .color(.yellow))

            // Aim marker on the goal line
            let aimX = (0.5 + aim * config.aimSpan) * w
            var marker = Path()
            marker.move(to: CGPoint(x: aimX, y: goalRect.maxY + 6))
            marker.addLine(to: CGPoint(x: aimX - 9, y: goalRect.maxY + 22))
            marker.addLine(to: CGPoint(x: aimX + 9, y: goalRect.maxY + 22))
            marker.closeSubpath()
            let onTarget = abs(aim * config.aimSpan) <= config.postHalfWidth
            ctx.fill(marker, with: .color(onTarget ? .cyan : .red))

            // Header ring
            let hp = pt(config.headerPoint.x, config.headerPoint.y)
            let ringR = 0.085 * w
            let ring = Path(ellipseIn: CGRect(x: hp.x - ringR, y: hp.y - ringR, width: ringR * 2, height: ringR * 2))
            ctx.stroke(ring, with: .color(snapshot.inWindow ? .green : .white.opacity(0.5)),
                       style: StrokeStyle(lineWidth: snapshot.inWindow ? 6 : 3, dash: snapshot.inWindow ? [] : [8, 6]))

            // Ball
            if snapshot.ballVisible {
                let bp = pt(snapshot.ball.x, snapshot.ball.y)
                let r = w * (0.022 + 0.03 * snapshot.ball.y)
                ctx.fill(Path(ellipseIn: CGRect(x: bp.x - r * 0.9, y: bp.y + r * 0.9, width: r * 1.8, height: r * 0.6)), with: .color(.black.opacity(0.25)))
                let ballRect = CGRect(x: bp.x - r, y: bp.y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: ballRect), with: .color(.white))
                ctx.stroke(Path(ellipseIn: ballRect), with: .color(.black), lineWidth: 1.5)
                ctx.fill(Path(ellipseIn: ballRect.insetBy(dx: r * 0.55, dy: r * 0.55)), with: .color(.black))
            }
        }
        .accessibilityHidden(true)
    }
}
