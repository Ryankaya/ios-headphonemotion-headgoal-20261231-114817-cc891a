import SwiftUI

struct GameView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            FieldView(snapshot: game.snapshot, aim: game.aim).ignoresSafeArea()
            hud
            overlay
        }
        .onAppear { game.prepare() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { motion.reconnectIfNeeded(reason: "app became active") } else { game.pause() }
        }
    }

    // MARK: HUD

    private var hud: some View {
        VStack {
            HStack {
                Text("\(game.snapshot.score)")
                    .font(.system(size: 44, weight: .heavy, design: .rounded)).monospacedDigit()
                    .accessibilityLabel("Score \(game.snapshot.score)")
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<GameConfig().startingLives, id: \.self) { i in
                        Image(systemName: i < game.snapshot.lives ? "heart.fill" : "heart")
                            .foregroundStyle(.red)
                    }
                }
                .font(.title2)
                .accessibilityLabel("\(game.snapshot.lives) lives")
                if game.screen == .playing {
                    Button { game.pause() } label: { Image(systemName: "pause.circle.fill").font(.title) }
                        .padding(.leading, 8)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal)
            Spacer()
            if let m = game.snapshot.message {
                Text(m).font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(.white).shadow(radius: 6)
                    .transition(.scale.combined(with: .opacity))
            } else if let hint = game.hint {
                Text(hint).font(.subheadline.weight(.semibold)).padding(10)
                    .background(.black.opacity(0.5), in: Capsule()).foregroundStyle(.white)
            }
            Spacer().frame(height: 120)
        }
        .animation(.spring(), value: game.snapshot.message)
    }

    // MARK: Overlays

    @ViewBuilder private var overlay: some View {
        switch game.screen {
        case .menu: menu
        case .countdown(let n):
            Text("\(n)").font(.system(size: 120, weight: .black, design: .rounded)).foregroundStyle(.white).shadow(radius: 8)
        case .playing: EmptyView()
        case .paused: panel(title: "Paused", subtitle: nil) {
            StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
            Button("Resume") { game.resume() }.buttonStyle(.borderedProminent).disabled(!game.canStart)
            Button("Quit") { game.quitToMenu() }.buttonStyle(.bordered)
        }
        case .over: panel(title: "Full time", subtitle: "You scored \(game.snapshot.score)") {
            Button("Play again") { game.startMatch() }.buttonStyle(.borderedProminent).disabled(!game.canStart)
            Button("Menu") { game.quitToMenu() }.buttonStyle(.bordered)
        }
        }
    }

    private var menu: some View {
        panel(title: "Head Goal", subtitle: "Crosses fly in. Turn your head to aim at the goal, then nod as the ball reaches the ring to head it in. Beat the keeper; three misses and it's over.") {
            StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
            if motion.state == .streaming {
                Label("AirPods connected", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.footnote)
            }
            Button { game.startMatch() } label: { Text("Kick off").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large).disabled(!game.canStart)
            if !game.canStart {
                Button("Retry connection") { motion.stop(); game.prepare() }.font(.footnote)
            }
            Toggle("Invert aiming", isOn: $game.invertAim).font(.footnote)
            if let error = motion.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
            Text(motion.diagnostics).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private func panel<Content: View>(title: String, subtitle: String?, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 14) {
            Text(title).font(.largeTitle.bold())
            if let subtitle { Text(subtitle).font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary) }
            content()
        }
        .padding(22)
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding()
    }
}
