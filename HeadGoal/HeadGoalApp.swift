import SwiftUI

@main
struct HeadGoalApp: App {
    @StateObject private var motion: MotionViewModel
    @StateObject private var game: GameViewModel
    @StateObject private var tv: TVRemoteViewModel

    init() {
        let m = MotionViewModel(service: HeadMotionService())
        _motion = StateObject(wrappedValue: m)
        _game = StateObject(wrappedValue: GameViewModel(motion: m, sound: SoundService(), cloud: CloudStore()))
        _tv = StateObject(wrappedValue: TVRemoteViewModel(motion: m))
    }

    var body: some Scene {
        WindowGroup {
            GameView().environmentObject(motion).environmentObject(game).environmentObject(tv)
        }
    }
}
