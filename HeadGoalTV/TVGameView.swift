import SwiftUI

struct TVGameView: View {
    @EnvironmentObject var host: PhoneLinkHost
    @EnvironmentObject var game: GameViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            StadiumBackground(weather: game.round.weather).equatable().ignoresSafeArea()
            ActionView(scene: game.scene, weather: game.round.weather, showsAim: game.showsAim, showsOpponents: game.showsOpponents).ignoresSafeArea()
            if game.isInMatch {
                if game.mode == .blind, game.screen != .timing { BlindCover(scene: game.scene) }
                ShotFeedback(scene: game.scene).ignoresSafeArea()
                if game.screen != .tutorial, game.screen != .timing { HUDView(scene: game.scene) }
                // Remote buttons only arrive while something has focus.
                Color.clear.contentShape(Rectangle()).focusable()
            }
            overlay
        }
        .preferredColorScheme(.dark)
        .onPlayPauseCommand { togglePause() }
        .onExitCommand(perform: back)
        .onAppear {
            host.onRecentre = { game.recentre() }
            host.onTogglePause = { togglePause() }
            FeedbackService.shared.forward = { host.send(.feedback($0)) }
            activate()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: activate()
            case .inactive: game.deactivate()
            default:
                game.deactivate()
                host.stop()
            }
        }
        .onChange(of: game.screen) {
            // Nobody touches the remote during a match, so the screen saver would start.
            UIApplication.shared.isIdleTimerDisabled = game.isInMatch
            host.show(game.isInMatch ? .playing : game.screen == .paused ? .paused : .menu)
        }
    }

    private func activate() {
        host.start()
        game.activate()
    }

    private func togglePause() {
        if game.screen == .paused { game.resume() } else { game.pause() }
    }

    /// The remote's Back button. On the home screen it is left to the system, which closes the app.
    private var back: (() -> Void)? {
        switch game.screen {
        case .home, .tv: return nil
        case .countdown, .playing: return { game.pause() }
        case .briefing: return { game.showCup() }
        case .timing: return { game.cancelTiming() }
        default: return { game.showHome() }
        }
    }

    @ViewBuilder private var overlay: some View {
        switch game.screen {
        case .home: TVHomeView()
        case .cup: TVCupView()
        case .settings: dimmed { SettingsView() }
        case .briefing(let i): dimmed { BriefingView(index: i) }
        case .blindBriefing: dimmed { BlindBriefingView() }
        case .tutorial: TVTutorialPanel(scene: game.scene)
        case .tutorialDone: dimmed { TutorialDoneView() }
        case .timing: TVTimingPanel()
        case .countdown(let n): CountdownView(n: n)
        case .playing, .tv: EmptyView()
        case .paused: dimmed { PausedView() }
        case .result(let r): dimmed { ResultView(result: r) }
        }
    }

    private func dimmed<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            content()
        }
    }
}
