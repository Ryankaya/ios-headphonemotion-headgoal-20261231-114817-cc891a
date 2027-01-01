import SwiftUI

struct HUDView: View {
    @EnvironmentObject var game: GameViewModel
    @ObservedObject var scene: SceneState

    var body: some View {
        let s = scene.snapshot
        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(s.score)").font(Theme.title(36)).monospacedDigit().contentTransition(.numericText())
                        .accessibilityLabel("Score \(s.score)")
                    if s.multiplier > 1 {
                        Label("×\(s.multiplier) streak", systemImage: "flame.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.heavy)).foregroundStyle(Theme.gold)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    HStack(spacing: 4) {
                        ForEach(0..<GameRules.startingLives, id: \.self) { i in
                            Image(systemName: i < s.lives ? "heart.fill" : "heart").foregroundStyle(i < s.lives ? Theme.coral : .white.opacity(0.4))
                        }
                    }
                    .font(.title3)
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(s.lives) lives left")
                    Text(goalText(s)).font(.system(.subheadline, design: .rounded).weight(.bold))
                }
            }
            if let goal = s.goalsToWin {
                HStack(spacing: 5) {
                    ForEach(0..<goal, id: \.self) { i in
                        Capsule().fill(i < s.goals ? Theme.lime : .white.opacity(0.22)).frame(height: 6 * Theme.scale)
                    }
                }
                #if os(tvOS)
                .frame(width: 320).frame(maxWidth: .infinity, alignment: .trailing)
                #endif
                .accessibilityHidden(true)
            }
            Spacer()
            #if os(tvOS)
            if game.screen == .playing {
                Text("Play/Pause button to pause").font(.caption).foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            #else
            if game.screen == .playing {
                HStack {
                    Button { game.recentre() } label: { Label("Re-centre", systemImage: "scope").padding(.horizontal, 14).frame(height: 44) }
                    Spacer()
                    Button { game.pause() } label: { Image(systemName: "pause.fill").frame(width: 44, height: 44) }.accessibilityLabel("Pause")
                }
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .buttonStyle(.plain)
                .background(alignment: .leading) { Capsule().fill(.black.opacity(0.4)).frame(width: 136) }
                .background(alignment: .trailing) { Circle().fill(.black.opacity(0.4)) }
            }
            #endif
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 3)
        .padding(.horizontal, 20).padding(.vertical, 8)
    }

    private func goalText(_ s: GameSnapshot) -> String {
        if let g = s.goalsToWin { return "\(s.goals) of \(g) goals" }
        return s.goals == 1 ? "1 goal" : "\(s.goals) goals"
    }
}

/// Result of the last shot, with advice when it didn't go in.
struct ShotFeedback: View {
    @EnvironmentObject var game: GameViewModel
    @ObservedObject var scene: SceneState

    var body: some View {
        GeometryReader { geo in
            Group {
                if let r = scene.snapshot.result {
                    VStack(spacing: 4) {
                        Text(r.title).font(Theme.title(52)).foregroundStyle(r.kind == .goal ? Theme.lime : Theme.coral)
                        if r.points > 0, game.mode != .practice { Text("+\(r.points)").font(Theme.title(26)) }
                        if !r.advice.isEmpty { Text(r.advice).font(.system(.headline, design: .rounded)).multilineTextAlignment(.center) }
                    }
                    .padding(.horizontal, 22 * Theme.scale).padding(.vertical, 12 * Theme.scale)
                    .background(Theme.ink.opacity(0.78), in: RoundedRectangle(cornerRadius: 22))
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else if let hint = game.hint {
                    Text(hint).font(.system(.headline, design: .rounded)).padding(.horizontal, 18).padding(.vertical, 12)
                        .background(Theme.ink.opacity(0.85), in: Capsule())
                }
            }
            .foregroundStyle(.white)
            .frame(width: geo.size.width)
            .position(x: geo.size.width / 2, y: geo.size.height * 0.53)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.65), value: scene.snapshot.result)
        .allowsHitTesting(false)
    }
}
