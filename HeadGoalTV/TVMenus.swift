import SwiftUI

struct TVHomeView: View {
    @EnvironmentObject var host: PhoneLinkHost
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel

    var body: some View {
        HStack(spacing: 60) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("HEAD GOAL").font(Theme.display(92)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Score with your head. Really.").font(.system(.title3, design: .rounded)).foregroundStyle(.white.opacity(0.85))
                }
                .padding(.bottom, 12)
                if isReady {
                    Label("\(host.phoneName ?? "iPhone") and AirPods ready", systemImage: "airpodspro")
                        .font(.system(.headline, design: .rounded)).foregroundStyle(Theme.lime)
                } else if host.phoneName != nil {
                    StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput)
                } else {
                    connectSteps
                }
                menu
            }
            .padding(50)
            .frame(width: 800)
            .background(Theme.card.opacity(0.95), in: RoundedRectangle(cornerRadius: 44))
            Spacer()
        }
        .foregroundStyle(.white)
    }

    private var isReady: Bool { motion.state == .streaming }

    @ViewBuilder private var menu: some View {
        VStack(spacing: 18) {
            if isReady {
                Button(game.progress.tutorialDone ? "Play the Cup" : "Learn to play") { game.play() }.buttonStyle(PrimaryButtonStyle()).focusedWhen(true)
                if game.progress.tutorialDone {
                    HStack(spacing: 18) {
                        Button { game.start(.survival) } label: { Label("Survival", systemImage: "flame.fill") }
                        Button { game.briefBlind() } label: { Label("Blind Header", systemImage: "ear.fill") }
                    }
                    Button { game.startTutorial() } label: { Label("Tutorial", systemImage: "questionmark.circle") }
                }
            }
            Button { game.showSettings() } label: { Label("Settings", systemImage: "gearshape.fill") }
        }
        .buttonStyle(SecondaryButtonStyle())
    }

    private var connectSteps: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Connect your iPhone").font(.system(.title3, design: .rounded).weight(.heavy))
            step(1, "Put in your AirPods and connect them to your iPhone.")
            step(2, "Open Head Goal on your iPhone, on the same Wi-Fi as this Apple TV.")
            step(3, "Tap Play on Apple TV" + (host.tvName.map { ", then choose \($0)." } ?? "."))
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 20) {
            Image(systemName: "\(n).circle.fill").font(.title3).foregroundStyle(Theme.lime)
            Text(text).font(.system(.body, design: .rounded)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TVCupView: View {
    @EnvironmentObject var game: GameViewModel
    @FocusState private var focused: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("The Cup").font(Theme.display(72))
                Spacer()
                Label("\(game.progress.totalStars) of \(Round.cup.count * 3)", systemImage: "star.fill")
                    .font(.system(.title3, design: .rounded)).foregroundStyle(Theme.gold)
            }
            Text("Score enough goals before you lose 3 lives. Every life you keep is a star.")
                .font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.8))
            Spacer()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 36), count: 4), spacing: 36) {
                ForEach(Round.cup.indices, id: \.self, content: tile)
            }
            .focusSection()
            Spacer()
        }
        .foregroundStyle(.white)
        .background(Theme.ink.opacity(0.93).ignoresSafeArea())
        .defaultFocus($focused, game.progress.nextRound)
    }

    private func tile(_ i: Int) -> some View {
        let r = Round.cup[i], open = game.progress.isUnlocked(i)
        return Button { game.brief(i) } label: {
            VStack(spacing: 14) {
                Image(systemName: open ? r.icon : "lock.fill").font(.system(size: 54, weight: .bold)).frame(height: 70)
                Text(r.name).font(.system(.headline, design: .rounded).weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                if open { StarRow(count: game.progress.stars[i] ?? 0, size: 26).frame(height: 34) }
                else { Text("Win round \(i)").font(.caption).opacity(0.8).frame(height: 34) }
            }
        }
        .buttonStyle(TileButtonStyle(isNext: open && i == game.progress.nextRound))
        .focused($focused, equals: i)
        .disabled(!open)
    }
}

private struct TileButtonStyle: ButtonStyle {
    let isNext: Bool
    func makeBody(configuration: Configuration) -> some View { Tile(configuration: configuration, isNext: isNext) }

    private struct Tile: View {
        let configuration: Configuration
        let isNext: Bool
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled
        var body: some View {
            configuration.label
                .padding(20).frame(maxWidth: .infinity, minHeight: 250)
                .background(isFocused ? Color(red: 0.18, green: 0.27, blue: 0.50) : Theme.card, in: RoundedRectangle(cornerRadius: 32))
                .overlay(RoundedRectangle(cornerRadius: 32).stroke(isFocused ? .white : isNext ? Theme.lime : .clear, lineWidth: 5))
                .opacity(isEnabled ? 1 : 0.5)
                .scaleEffect(isFocused ? 1.06 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}

/// Instructions beside the goal, so they never cover it.
struct TVCoachPanel: View {
    let icon: String
    let progress: Double
    let title: String
    let detail: String
    let footnote: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 20) {
                ZStack {
                    Circle().stroke(.white.opacity(0.18), lineWidth: 10)
                    Circle().trim(from: 0, to: progress).stroke(Theme.lime, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: icon).font(.system(size: 46, weight: .bold)).foregroundStyle(Theme.lime)
                }
                .frame(width: 116, height: 116)
                Text(title).font(.system(.title3, design: .rounded).weight(.heavy))
                Text(detail).font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.88))
                Text(footnote).font(.caption).foregroundStyle(.white.opacity(0.6)).padding(.top, 8)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(36)
            .frame(width: 500, alignment: .leading)
            .background(Theme.ink.opacity(0.9), in: RoundedRectangle(cornerRadius: 36))
            Spacer()
        }
        .foregroundStyle(.white)
        .allowsHitTesting(false)
    }
}

struct TVTutorialPanel: View {
    @EnvironmentObject var game: GameViewModel
    @ObservedObject var scene: SceneState

    var body: some View {
        let step = game.coach.step, goals = scene.snapshot.goals
        TVCoachPanel(icon: step.icon,
                     progress: step == .practice ? Double(goals) / Double(Round.practice.goalsToWin ?? 1) : game.coach.progress,
                     title: step.title(goals: goals), detail: step.detail(goals: goals),
                     footnote: "Step \(step.rawValue + 1) of \(TutorialCoach.Step.allCases.count)  ·  Press Back to quit")
            .animation(.easeOut(duration: 0.2), value: step)
    }
}

struct TVTimingPanel: View {
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        TVCoachPanel(icon: "metronome.fill", progress: game.timing.progress, title: "Match your TV's timing",
                     detail: "TVs show the picture a little late. Nod each time the two rings meet, and Head Goal will adjust to you.",
                     footnote: "For the best result, turn on your TV's Game Mode.  ·  Press Back to stop")
    }
}
