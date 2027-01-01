import SwiftUI

struct TutorialOverlay: View {
    @EnvironmentObject var game: GameViewModel
    @ObservedObject var scene: SceneState

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    ForEach(TutorialCoach.Step.allCases, id: \.self) { step in
                        Capsule().fill(step.rawValue <= game.coach.step.rawValue ? Theme.lime : .white.opacity(0.25)).frame(width: 26, height: 6)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(game.coach.step.rawValue + 1) of \(TutorialCoach.Step.allCases.count)")
                Spacer()
                Button("Quit") { game.showHome() }
                    .font(.system(.body, design: .rounded).weight(.bold)).frame(minWidth: 44, minHeight: 44)
            }
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.white.opacity(0.18), lineWidth: 5)
                    Circle().trim(from: 0, to: progress).stroke(Theme.lime, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: game.coach.step.icon).font(.title2.weight(.bold)).foregroundStyle(Theme.lime)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text(game.coach.step.title(goals: scene.snapshot.goals)).font(.system(.title3, design: .rounded).weight(.heavy))
                    Text(game.coach.step.detail(goals: scene.snapshot.goals)).font(.subheadline).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(Theme.ink.opacity(0.88), in: RoundedRectangle(cornerRadius: 22))
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .animation(.easeOut(duration: 0.2), value: game.coach.step)
    }

    private var progress: Double {
        game.coach.step == .practice ? Double(scene.snapshot.goals) / Double(Round.practice.goalsToWin ?? 1) : game.coach.progress
    }
}
