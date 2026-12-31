import SwiftUI

@main
struct HeadGoalApp: App {
    @StateObject private var motion: MotionViewModel
    @StateObject private var game: GameViewModel

    init() {
        let m = MotionViewModel()
        _motion = StateObject(wrappedValue: m)
        _game = StateObject(wrappedValue: GameViewModel(motion: m))
    }

    var body: some Scene {
        WindowGroup {
            GameView().environmentObject(motion).environmentObject(game)
        }
    }
}
