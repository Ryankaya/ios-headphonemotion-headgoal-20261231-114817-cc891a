import SwiftUI

/// Says what is missing before play can go on. The Apple TV counterpart of the iPhone's banner.
struct StatusBanner: View {
    @EnvironmentObject var host: PhoneLinkHost
    let state: ConnectionState
    let headphonesAreOutput: Bool

    var body: some View {
        if state != .streaming {
            Label(text, systemImage: host.phoneName == nil ? "iphone" : "airpodspro")
                .fixedSize(horizontal: false, vertical: true)
                .font(.system(.body, design: .rounded).weight(.medium))
                .foregroundStyle(.orange)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 24))
        }
    }

    private var text: String {
        guard let phone = host.phoneName else { return "Your iPhone isn't connected. Open Head Goal on it and tap Play on Apple TV." }
        switch host.phoneState {
        case .denied: return "Motion access is off on \(phone). Turn it on for Head Goal in the iPhone's Settings."
        case .unsupported: return "\(phone) can't read head movement from headphones."
        default:
            return headphonesAreOutput ? "Waiting for your AirPods. Make sure they are in your ears."
                                       : "Your AirPods aren't connected to \(phone). Choose them on the iPhone."
        }
    }
}
