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
                    Image(systemName: icon).font(.title2.weight(.bold)).foregroundStyle(Theme.lime)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(.title3, design: .rounded).weight(.heavy))
                    Text(detail).font(.subheadline).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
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

    private var icon: String {
        switch game.coach.step {
        case .centre: return "face.smiling"
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        case .nod: return "arrow.down"
        case .practice: return "soccerball"
        }
    }

    private var title: String {
        switch game.coach.step {
        case .centre: return "Look at the screen"
        case .left: return "Turn your head left"
        case .right: return "Now turn right"
        case .nod: return "Face forward and nod twice"
        case .practice: return scene.snapshot.goals == 0 ? "Your first header" : "Now with real timing"
        }
    }

    private var detail: String {
        switch game.coach.step {
        case .centre: return "Hold still for a moment. You are the player in green, and their head copies yours."
        case .left: return "Turning moves your aim. Keep your eyes on the screen."
        case .right: return "The dotted line shows where the ball will go."
        case .nod: return "A quick nod heads the ball, like saying yes."
        case .practice:
            return scene.snapshot.goals == 0
                ? "The ball will wait for you. Aim away from the keeper until the marker is green, then nod."
                : "The outer ring closes in as the ball arrives. Nod when the two rings meet."
        }
    }
}
