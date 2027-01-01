import SwiftUI

struct HomeView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    @EnvironmentObject var tv: TVRemoteViewModel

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
                Button { game.showTV() } label: { Label("Play on \(tv.rememberedTV ?? "Apple TV")", systemImage: "appletv.fill").lineLimit(1) }
                    .buttonStyle(SecondaryButtonStyle())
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
