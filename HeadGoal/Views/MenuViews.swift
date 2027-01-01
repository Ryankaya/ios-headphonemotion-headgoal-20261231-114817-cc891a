import SwiftUI

struct BriefingView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    let index: Int

    var body: some View {
        let r = Round.cup[index]
        VStack(spacing: 14) {
            Image(systemName: r.icon).font(.system(size: 40 * Theme.scale, weight: .bold)).foregroundStyle(Theme.lime)
            Text("Round \(index + 1)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(.white.opacity(0.7))
            Text(r.name).font(Theme.title(32)).multilineTextAlignment(.center)
            Text(r.lesson).font(.system(.body, design: .rounded)).multilineTextAlignment(.center)
            HStack(spacing: 20) {
                Label("Score \(r.goalsToWin ?? 0)", systemImage: "soccerball").foregroundStyle(Theme.lime)
                Label("3 lives", systemImage: "heart.fill").foregroundStyle(Theme.coral)
            }
            .font(.system(.headline, design: .rounded))
            if motion.state != .streaming { StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput) }
            Button("Kick off") { game.start(.cup(index)) }.buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming)
            Button("Back") { game.showCup() }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }
}

struct TutorialDoneView: View {
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        VStack(spacing: 14) {
            Text("You've got it").font(Theme.title(34))
            VStack(alignment: .leading, spacing: 12) {
                tip("arrow.left.and.right", "Turn to aim. Green means open, red means covered or wide.")
                tip("circle.circle", "Nod when the rings meet. Perfect timing beats the keeper's dive.")
                tip("bolt.fill", "Nod harder for a power shot. It's faster, but it flies wider.")
                tip("flame.fill", "Goals in a row multiply your score.")
                tip("heart.fill", "A save, a block, a wide shot or a miss costs a life.")
            }
            Button("Play round 1") { game.brief(0) }.buttonStyle(PrimaryButtonStyle())
            Button("Home") { game.showHome() }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private func tip(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.headline).foregroundStyle(Theme.lime).frame(width: 28 * Theme.scale)
            Text(text).font(.system(.body, design: .rounded)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct PausedView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        VStack(spacing: 14) {
            Text("Paused").font(Theme.title(34))
            if motion.state == .streaming {
                Text("Face the screen before you resume.").font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.8))
            } else {
                StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
            }
            Button("Resume") { game.resume() }.buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming).focusedWhen(motion.state == .streaming)
            Button("Quit to home") { game.showHome() }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }
}

struct ResultView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    let result: MatchResult

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(Theme.title(34)).foregroundStyle(result.won ? Theme.lime : .white).multilineTextAlignment(.center)
            if case .cup = result.mode, result.won { StarRow(count: result.stars, size: 38 * Theme.scale) }
            Text("\(result.score)").font(Theme.title(54)).monospacedDigit()
            if result.isNewBest, result.mode == .survival || result.mode == .blind {
                Label("New best", systemImage: "trophy.fill").font(.system(.headline, design: .rounded)).foregroundStyle(Theme.gold)
            }
            Text("\(result.goals) \(result.goals == 1 ? "goal" : "goals")  ·  best streak \(result.bestStreak)")
                .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(.white.opacity(0.75))
            if case .cup(let i) = result.mode, result.won, i + 1 < Round.cup.count {
                Button("Next: \(Round.cup[i + 1].name)") { game.brief(i + 1) }.buttonStyle(PrimaryButtonStyle())
                Button("Play again") { game.replay() }.buttonStyle(SecondaryButtonStyle()).disabled(motion.state != .streaming)
            } else {
                Button("Play again") { game.replay() }.buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming)
            }
            Button("Home") { game.showHome() }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private var title: String {
        guard case .cup(let i) = result.mode else { return "Full time" }
        if !result.won { return "So close" }
        return i == Round.cup.count - 1 ? "You won the Cup!" : "Round won!"
    }
}

struct SettingsView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        VStack(spacing: 16) {
            Text("Settings").font(Theme.title(30))
            #if os(tvOS)
            Group {
                Button("Sound: \(game.soundOn ? "On" : "Off")") { game.soundOn.toggle() }
                Button("Flip left and right: \(game.invertAim ? "On" : "Off")") { game.invertAim.toggle() }
            }
            .buttonStyle(SecondaryButtonStyle())
            Text("Flip if your aim moves the wrong way.").font(.footnote).foregroundStyle(.white.opacity(0.7))
            Button("Match your TV's timing") { game.startTiming() }.buttonStyle(SecondaryButtonStyle())
                .disabled(motion.state != .streaming)
            #else
            Toggle("Sound", isOn: $game.soundOn)
            Toggle(isOn: $game.invertAim) {
                Text("Flip left and right")
                Text("Use this if your aim moves the wrong way.").font(.footnote).foregroundStyle(.white.opacity(0.7))
            }
            #endif
            Button("Done") { game.showHome() }.buttonStyle(PrimaryButtonStyle())
        }
        .font(.system(.body, design: .rounded).weight(.semibold))
        .tint(Theme.lime)
        .card()
    }
}
