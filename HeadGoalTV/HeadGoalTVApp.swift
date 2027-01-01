import SwiftUI

@main
struct HeadGoalTVApp: App {
    @StateObject private var host: PhoneLinkHost
    @StateObject private var motion: MotionViewModel
    @StateObject private var game: GameViewModel

    init() {
        let h = PhoneLinkHost()
        let m = MotionViewModel(service: h.motion)
        _host = StateObject(wrappedValue: h)
        _motion = StateObject(wrappedValue: m)
        _game = StateObject(wrappedValue: GameViewModel(motion: m, sound: TVSound(host: h), measuresTiming: true, cloud: CloudStore()))
    }

    var body: some Scene {
        WindowGroup {
            TVGameView().environmentObject(host).environmentObject(motion).environmentObject(game)
        }
    }
}
