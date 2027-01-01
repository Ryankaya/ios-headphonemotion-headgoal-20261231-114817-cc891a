import SwiftUI

/// The iPhone while it is the controller for an Apple TV.
struct TVRemoteView: View {
    @EnvironmentObject var motion: MotionViewModel
    @EnvironmentObject var game: GameViewModel
    @EnvironmentObject var tv: TVRemoteViewModel

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button { tv.leave(); game.showHome() } label: { Image(systemName: "chevron.left").font(.title3.bold()).frame(width: 44, height: 44) }
                    .accessibilityLabel("Back")
                Spacer()
            }
            Spacer()
            Image(systemName: "appletv.fill").font(.system(size: 64)).foregroundStyle(Theme.lime)
            switch tv.phase {
            case .searching: picker
            case .connecting(let name):
                Text("Connecting to \(name)").font(Theme.display(28)).multilineTextAlignment(.center)
                ProgressView().tint(.white)
                Text("Make sure Head Goal is open on your Apple TV.").foregroundStyle(.white.opacity(0.8))
                let others = tv.tvNames.filter { $0 != name }
                if !others.isEmpty {
                    Text("Or choose another TV").font(.subheadline.weight(.semibold)).padding(.top, 8)
                    ForEach(others, id: \.self) { other in
                        Button { tv.connect(to: other) } label: { Label(other, systemImage: "appletv") }.buttonStyle(SecondaryButtonStyle())
                    }
                }
            case .connected(let name): controls(name)
            }
            if let problem = tv.problem { Text(problem).font(.subheadline).foregroundStyle(.orange).multilineTextAlignment(.center) }
            Spacer()
            if motion.state != .streaming { StatusBanner(state: motion.state, headphonesAreOutput: motion.headphonesAreOutput) }
        }
        .font(.system(.body, design: .rounded))
        .foregroundStyle(.white)
        .frame(maxWidth: 460)
        .padding(.horizontal, 20).padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.ink.opacity(0.95).ignoresSafeArea())
        .onAppear { tv.open() }
    }

    @ViewBuilder private var picker: some View {
        Text("Play on Apple TV").font(Theme.display(30))
        Text("Open Head Goal on your Apple TV. Your iPhone and Apple TV need to be on the same Wi-Fi.")
            .multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8))
        if tv.tvNames.isEmpty {
            HStack(spacing: 10) { ProgressView().tint(.white); Text("Looking for your Apple TV") }.padding(.top, 8)
        }
        ForEach(tv.tvNames, id: \.self) { name in
            Button { tv.connect(to: name) } label: { Label(name, systemImage: "appletv") }.buttonStyle(PrimaryButtonStyle())
        }
    }

    @ViewBuilder private func controls(_ name: String) -> some View {
        Text("Playing on \(name)").font(Theme.display(28)).multilineTextAlignment(.center)
        Text(motion.state == .streaming
             ? "Look at the TV and use its remote for the menus. Keep this screen open."
             : "Connect your AirPods to start.")
            .multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8))
        if tv.activity != .menu {
            Button { tv.togglePause() } label: {
                Label(tv.activity == .paused ? "Resume" : "Pause", systemImage: tv.activity == .paused ? "play.fill" : "pause.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            Button { tv.recentre() } label: { Label("Re-centre", systemImage: "scope") }.buttonStyle(SecondaryButtonStyle())
        }
    }
}
