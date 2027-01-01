import SwiftUI

struct CountdownView: View {
    @EnvironmentObject var game: GameViewModel
    let n: Int

    var body: some View {
        VStack(spacing: 6) {
            Text("\(n)").font(Theme.title(130))
            Text(game.mode == .blind ? "Face forward, eyes closed" : "Face the screen").font(.system(.title3, design: .rounded).weight(.bold))
        }
        .foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 10)
    }
}
