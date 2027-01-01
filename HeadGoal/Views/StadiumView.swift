import SwiftUI

/// Maps goal units to screen points. The camera stands behind the player, facing the goal.
struct PitchGeometry {
    let size: CGSize
    var w: Double { size.width }
    var h: Double { size.height }
    var unit: Double { min(w, h * 0.5) }
    /// On a wide screen the goal comes closer, otherwise it would be lost in the middle of a TV.
    var far: Double { unit * (w > h ? 1.55 : 1) }
    var midX: Double { w / 2 }
    var goalHalf: Double { far * 0.38 }
    var goalBottom: Double { h * 0.42 }
    var goalTop: Double { goalBottom - far * 0.30 }
    var horizon: Double { goalBottom - unit * 0.07 }
    var contact: CGPoint { CGPoint(x: midX, y: h * 0.62) }
    var ringRadius: Double { unit * 0.085 }
    var head: CGPoint { CGPoint(x: midX, y: h * 0.62 + unit * 0.245) }

    func x(_ u: Double) -> Double { midX + u * goalHalf }
    func y(_ height: Double) -> Double { goalBottom - height * (goalBottom - goalTop) }
}

/// Sky, crowd, boards, grass and goal. Never changes during play, so it isn't redrawn per frame.
struct StadiumBackground: View, Equatable {
    let weather: Weather

    var body: some View {
        Canvas { ctx, size in
            let g = PitchGeometry(size: size)
            let rain = weather == .rain
            let sky = Gradient(colors: rain
                ? [Color(red: 0.07, green: 0.09, blue: 0.14), Color(red: 0.20, green: 0.25, blue: 0.33)]
                : [Color(red: 0.03, green: 0.05, blue: 0.16), Color(red: 0.16, green: 0.20, blue: 0.48)])
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: g.horizon)))

            // Crowd
            let standTop = g.goalTop - g.unit * 0.24
            ctx.fill(Path(CGRect(x: 0, y: standTop, width: g.w, height: g.horizon - standTop)), with: .color(Color(red: 0.05, green: 0.06, blue: 0.13)))
            let palette: [Color] = [Theme.lime, .white, Color(red: 0.35, green: 0.55, blue: 1), Theme.coral, Color(red: 0.55, green: 0.42, blue: 0.35)]
            let step = g.unit * 0.032
            var row = 0
            var y = standTop + step * 0.6
            while y < g.horizon - step {
                var x = row % 2 == 0 ? 0 : step / 2
                var column = 0
                while x < g.w + step {
                    let n = noise(row, column)
                    let r = step * 0.34
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r + n * 3, width: r * 2, height: r * 2)),
                             with: .color(palette[Int(n * 4.99)].opacity(0.22 + 0.4 * noise(column, row))))
                    x += step; column += 1
                }
                y += step * 0.9; row += 1
            }

            // Floodlights
            for side in [-1.0, 1.0] {
                let c = CGPoint(x: g.midX + side * g.w * 0.40, y: standTop - g.unit * 0.07)
                let glow = g.unit * 0.42
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - glow, y: c.y - glow, width: glow * 2, height: glow * 2)),
                         with: .radialGradient(Gradient(colors: [.white.opacity(rain ? 0.3 : 0.45), .clear]), center: c, startRadius: 0, endRadius: glow))
            }

            // Advertising boards
            let boards = CGRect(x: 0, y: g.horizon - g.unit * 0.055, width: g.w, height: g.unit * 0.055)
            ctx.fill(Path(boards), with: .color(Color(red: 0.10, green: 0.16, blue: 0.42)))
            ctx.fill(Path(CGRect(x: 0, y: boards.minY, width: g.w, height: 2)), with: .color(Theme.lime.opacity(0.8)))

            // Grass, mown in bands that widen towards the camera
            let depth = g.h - g.horizon
            for i in 0..<10 {
                let a = pow(Double(i) / 10, 1.7), b = pow(Double(i + 1) / 10, 1.7)
                let light = i % 2 == 0 ? 0.0 : 0.05
                let dim = rain ? 0.78 : 1.0
                ctx.fill(Path(CGRect(x: 0, y: g.horizon + a * depth, width: g.w, height: (b - a) * depth + 1)),
                         with: .color(Color(red: (0.10 + light) * dim, green: (0.46 + light) * dim, blue: (0.22 + light * 0.5) * dim)))
            }
            // Six-yard and penalty boxes
            var lines = Path()
            for (half, far, bottom) in [(1.25, 1.55, 0.10), (1.75, 2.9, 0.42)] {
                let y2 = g.goalBottom + bottom * (g.h - g.goalBottom)
                lines.move(to: CGPoint(x: g.x(-half), y: g.goalBottom))
                lines.addLine(to: CGPoint(x: g.x(-far), y: y2))
                lines.addLine(to: CGPoint(x: g.x(far), y: y2))
                lines.addLine(to: CGPoint(x: g.x(half), y: g.goalBottom))
            }
            lines.move(to: CGPoint(x: 0, y: g.goalBottom)); lines.addLine(to: CGPoint(x: g.w, y: g.goalBottom))
            ctx.stroke(lines, with: .color(.white.opacity(0.55)), lineWidth: 2.5)

            // Goal
            let goal = CGRect(x: g.x(-1), y: g.goalTop, width: g.goalHalf * 2, height: g.goalBottom - g.goalTop)
            ctx.fill(Path(goal), with: .color(.black.opacity(0.42)))
            var net = Path()
            for i in 0...16 { let x = goal.minX + goal.width * Double(i) / 16; net.move(to: CGPoint(x: x, y: goal.minY)); net.addLine(to: CGPoint(x: x, y: goal.maxY)) }
            for i in 0...7 { let y = goal.minY + goal.height * Double(i) / 7; net.move(to: CGPoint(x: goal.minX, y: y)); net.addLine(to: CGPoint(x: goal.maxX, y: y)) }
            ctx.stroke(net, with: .color(.white.opacity(0.22)), lineWidth: 1)
            var frame = Path()
            frame.move(to: CGPoint(x: goal.minX, y: goal.maxY)); frame.addLine(to: CGPoint(x: goal.minX, y: goal.minY))
            frame.addLine(to: CGPoint(x: goal.maxX, y: goal.minY)); frame.addLine(to: CGPoint(x: goal.maxX, y: goal.maxY))
            ctx.stroke(frame, with: .color(.white), style: StrokeStyle(lineWidth: g.unit * 0.018, lineCap: .round, lineJoin: .round))

            // Darken the bottom so the player and controls stand out
            ctx.fill(Path(CGRect(x: 0, y: g.h * 0.6, width: g.w, height: g.h * 0.4)),
                     with: .linearGradient(Gradient(colors: [.clear, .black.opacity(0.45)]), startPoint: CGPoint(x: 0, y: g.h * 0.6), endPoint: CGPoint(x: 0, y: g.h)))
        }
        .accessibilityHidden(true)
    }

    private func noise(_ a: Int, _ b: Int) -> Double {
        let v = sin(Double(a) * 12.9898 + Double(b) * 78.233) * 43758.5453
        return v - floor(v)
    }
}
