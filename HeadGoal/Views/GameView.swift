import SwiftUI

struct GameView: View {
    @EnvironmentObject var game: GameViewModel
    @EnvironmentObject var tv: TVRemoteViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            StadiumBackground(weather: game.round.weather).equatable().ignoresSafeArea()
            ActionView(scene: game.scene, weather: game.round.weather, showsAim: game.showsAim, showsOpponents: game.showsOpponents).ignoresSafeArea()
            if game.isInMatch {
                if game.mode == .blind { BlindCover(scene: game.scene) }
                ShotFeedback(scene: game.scene).ignoresSafeArea()
                if game.screen != .tutorial { HUDView(scene: game.scene) }
            }
            overlay
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(game.isInMatch)
        .persistentSystemOverlays(game.isInMatch ? .hidden : .automatic)
        .onAppear { game.activate(); keepAwake() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { game.activate() } else { game.deactivate() }
            if game.screen == .tv {
                if phase == .active { tv.open() } else if phase == .background { tv.suspend() }
            }
        }
        .onChange(of: game.screen) { _ in keepAwake() }
    }

    /// Players use their head, not the screen, so auto-lock would interrupt a match.
    private func keepAwake() { UIApplication.shared.isIdleTimerDisabled = game.isInMatch || game.screen == .tv }

    @ViewBuilder private var overlay: some View {
        switch game.screen {
        case .home: HomeView()
        case .cup: CupView()
        case .settings: dimmed { SettingsView() }
        case .briefing(let i): dimmed { BriefingView(index: i) }
        case .blindBriefing: dimmed { BlindBriefingView() }
        case .tutorial: TutorialOverlay(scene: game.scene)
        case .tutorialDone: dimmed { TutorialDoneView() }
        case .countdown(let n): CountdownView(n: n)
        case .tv: TVRemoteView()
        case .playing, .timing: EmptyView()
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
