import SwiftUI

struct HomeView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                if motion.state == .streaming {
                    Label("AirPods ready", systemImage: "airpodspro")
                        .font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(Theme.lime)
                        .padding(.horizontal, 12).padding(.vertical, 8).background(Theme.ink.opacity(0.7), in: Capsule())
                }
                Spacer()
                Button { game.showSettings() } label: { Image(systemName: "gearshape.fill").font(.title3).frame(width: 44, height: 44) }
                    .accessibilityLabel("Settings")
            }
            VStack(spacing: 2) {
                Text("HEAD GOAL").font(Theme.display(50)).minimumScaleFactor(0.6).lineLimit(1)
                Text("Score with your head. Really.").font(.system(.headline, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            }
            .shadow(color: .black.opacity(0.5), radius: 6)
            Spacer()
            VStack(spacing: 10) {
                if motion.state != .streaming {
                    StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
                    if let e = motion.errorMessage { Text(e).font(.footnote).foregroundStyle(Theme.coral) }
                }
                Button { game.play() } label: { Text(game.progress.tutorialDone ? "Play the Cup" : "Learn to play") }
                    .buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming)
                if game.progress.tutorialDone {
                    HStack(spacing: 10) {
                        Button { game.start(.survival) } label: { Label("Survival", systemImage: "flame.fill") }
                        Button { game.startTutorial() } label: { Label("Tutorial", systemImage: "questionmark.circle") }
                    }
                    .buttonStyle(SecondaryButtonStyle()).disabled(motion.state != .streaming)
                    Button { game.briefBlind() } label: { Label("Blind Header", systemImage: "ear.fill") }
                        .buttonStyle(SecondaryButtonStyle()).disabled(motion.state != .streaming)
                    if let bests {
                        Text(bests).font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(Theme.gold)
                    }
                }
            }
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 26))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 460)
        .padding(.horizontal, 20).padding(.bottom, 8)
    }
}

extension HomeView {
    private var bests: String? {
        var parts: [String] = []
        if game.progress.survivalBest > 0 { parts.append("Survival best \(game.progress.survivalBest.formatted())") }
        if let b = game.progress.blindBest, b > 0 { parts.append("Blind best \(b.formatted())") }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }
}

struct CupView: View {
    @EnvironmentObject var game: GameViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { game.showHome() } label: { Image(systemName: "chevron.left").font(.title3.bold()).frame(width: 44, height: 44) }.accessibilityLabel("Back")
                Spacer()
                Label("\(game.progress.totalStars) of \(Round.cup.count * 3)", systemImage: "star.fill")
                    .font(.system(.headline, design: .rounded)).foregroundStyle(Theme.gold)
            }
            Text("The Cup").font(Theme.display(38)).frame(maxWidth: .infinity, alignment: .leading)
            Text("Score enough goals before you lose 3 lives. Every life you keep is a star.")
                .font(.subheadline).foregroundStyle(.white.opacity(0.8)).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 14)
            ScrollView {
                VStack(spacing: 10) { ForEach(Round.cup.indices, id: \.self, content: row) }.padding(.bottom, 20)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 500)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(Theme.ink.opacity(0.93).ignoresSafeArea())
    }

    private func row(_ i: Int) -> some View {
        let r = Round.cup[i], open = game.progress.isUnlocked(i), isNext = i == game.progress.nextRound
        return Button { game.brief(i) } label: {
            HStack(spacing: 14) {
                Image(systemName: open ? r.icon : "lock.fill").font(.title3.bold())
                    .foregroundStyle(isNext && open ? Theme.ink : .white)
                    .frame(width: 48, height: 48)
                    .background(isNext && open ? Theme.lime : .white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.name).font(.system(.headline, design: .rounded).weight(.heavy))
                    Text(open ? "Score \(r.goalsToWin ?? 0) goals" : "Win round \(i) to unlock").font(.subheadline).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                if open { StarRow(count: game.progress.stars[i] ?? 0, size: 15) }
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(isNext && open ? Theme.lime : .clear, lineWidth: 2))
            .opacity(open ? 1 : 0.55)
        }
        .buttonStyle(.plain).disabled(!open)
    }
}

struct BriefingView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    let index: Int

    var body: some View {
        let r = Round.cup[index]
        VStack(spacing: 14) {
            Image(systemName: r.icon).font(.system(size: 40, weight: .bold)).foregroundStyle(Theme.lime)
            Text("Round \(index + 1)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(.white.opacity(0.7))
            Text(r.name).font(Theme.display(32)).multilineTextAlignment(.center)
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
            Text("You've got it").font(Theme.display(34))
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
            Image(systemName: icon).font(.headline).foregroundStyle(Theme.lime).frame(width: 28)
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
            Text("Paused").font(Theme.display(34))
            if motion.state == .streaming {
                Text("Face the screen before you resume.").font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.8))
            } else {
                StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
            }
            Button("Resume") { game.resume() }.buttonStyle(PrimaryButtonStyle()).disabled(motion.state != .streaming)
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
            Text(title).font(Theme.display(34)).foregroundStyle(result.won ? Theme.lime : .white).multilineTextAlignment(.center)
            if case .cup = result.mode, result.won { StarRow(count: result.stars, size: 38) }
            Text("\(result.score)").font(Theme.display(54)).monospacedDigit()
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
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        VStack(spacing: 16) {
            Text("Settings").font(Theme.display(30))
            Toggle("Sound", isOn: $game.soundOn)
            Toggle(isOn: $game.invertAim) {
                Text("Flip left and right")
                Text("Use this if your aim moves the wrong way.").font(.footnote).foregroundStyle(.white.opacity(0.7))
            }
            Button("Done") { game.showHome() }.buttonStyle(PrimaryButtonStyle())
        }
        .font(.system(.body, design: .rounded).weight(.semibold))
        .tint(Theme.lime)
        .card()
    }
}
