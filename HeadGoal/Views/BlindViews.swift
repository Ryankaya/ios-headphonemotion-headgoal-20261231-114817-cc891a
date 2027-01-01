import SwiftUI

struct BlindBriefingView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "ear.fill").font(.system(size: 40 * Theme.scale, weight: .bold)).foregroundStyle(Theme.lime)
            Text("Blind Header").font(Theme.title(32))
            Text("Close your eyes and play by ear. Sit or stand still somewhere safe.")
                .font(.system(.body, design: .rounded)).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                step("bell.fill", "The bell rings from the gap in the goal. Turn towards it until it rings faster.")
                step("wind", "The rushing sound is the ball, coming from your left or right.")
                step("3.circle.fill", "Three beeps count you in. Nod on the third.")
            }
            if motion.state != .streaming { StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput) }
            Button("Start") { game.start(.blind) }.buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming)
            Button("Back") { game.showHome() }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private func step(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.headline).foregroundStyle(Theme.lime).frame(width: 28 * Theme.scale)
            Text(text).font(.system(.body, design: .rounded)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// Hides the pitch, so peeking doesn't help.
struct BlindCover: View {
    @EnvironmentObject var game: GameViewModel
    @ObservedObject var scene: SceneState

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            if game.screen == .playing, scene.snapshot.result == nil {
                VStack(spacing: 14) {
                    Image(systemName: "ear.fill").font(.system(size: 72 * Theme.scale, weight: .bold)).foregroundStyle(Theme.lime)
                    Text("Close your eyes").font(Theme.title(30))
                    Text("Turn until the bell rings faster.\nNod on the third beep.")
                        .font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
            }
        }
    }
}
