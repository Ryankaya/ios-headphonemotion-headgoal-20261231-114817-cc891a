import SwiftUI

struct GameView: View {
    @EnvironmentObject var game: GameViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            StadiumBackground(weather: game.round.weather).equatable().ignoresSafeArea()
            ActionView(scene: game.scene, weather: game.round.weather, showsAim: showsAim, showsOpponents: showsOpponents).ignoresSafeArea()
            if isInMatch {
                if game.mode == .blind { BlindCover(scene: game.scene) }
                ShotFeedback(scene: game.scene).ignoresSafeArea()
                if game.screen != .tutorial { HUDView(scene: game.scene) }
            }
            overlay
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(isInMatch)
        .persistentSystemOverlays(isInMatch ? .hidden : .automatic)
        .onAppear { game.activate(); keepAwake() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { game.activate() } else { game.deactivate() }
        }
        .onChange(of: game.screen) { _ in keepAwake() }
    }

    private var isInMatch: Bool {
        switch game.screen {
        case .playing, .countdown, .tutorial: return true
        default: return false
        }
    }

    private var showsAim: Bool {
        switch game.screen {
        case .playing, .countdown: return true
        case .tutorial: return game.coach.step != .centre
        default: return false
        }
    }

    private var showsOpponents: Bool { game.screen != .tutorial || game.coach.step == .practice }

    /// Players use their head, not the screen, so auto-lock would interrupt a match.
    private func keepAwake() { UIApplication.shared.isIdleTimerDisabled = isInMatch }

    @ViewBuilder private var overlay: some View {
        switch game.screen {
        case .home: HomeView()
        case .cup: CupView()
        case .settings: dimmed { SettingsView() }
        case .briefing(let i): dimmed { BriefingView(index: i) }
        case .blindBriefing: dimmed { BlindBriefingView() }
        case .tutorial: TutorialOverlay(scene: game.scene)
        case .tutorialDone: dimmed { TutorialDoneView() }
        case .countdown(let n):
            VStack(spacing: 6) {
                Text("\(n)").font(Theme.display(130))
                Text(game.mode == .blind ? "Face forward, eyes closed" : "Face the screen").font(.system(.title3, design: .rounded).weight(.bold))
            }
            .foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 10)
        case .playing: EmptyView()
        case .paused: dimmed { PausedView() }
        case .result(let r): dimmed { ResultView(result: r) }
        }
    }

    private func dimmed<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            ScrollView { content().frame(maxWidth: .infinity) }.scrollBounceBehavior16()
        }
    }
}

private extension View {
    /// Cards scroll only when large text needs it (iOS 16.4+), and sit in the middle of the screen.
    @ViewBuilder func scrollBounceBehavior16() -> some View {
        if #available(iOS 17.0, *) { self.scrollBounceBehavior(.basedOnSize).defaultScrollAnchor(.center) }
        else if #available(iOS 16.4, *) { self.scrollBounceBehavior(.basedOnSize) } else { self }
    }
}
