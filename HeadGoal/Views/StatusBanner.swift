import AVKit
import SwiftUI

struct StatusBanner: View {
    let state: ConnectionState
    let headphonesAreOutput: Bool

    var body: some View {
        if let (icon, text, color) = content {
            VStack(spacing: 10) {
                Label(text, systemImage: icon)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(color)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                if state == .waitingForHeadphones, !headphonesAreOutput {
                    HStack {
                        Text("Choose AirPods").font(.subheadline.weight(.semibold))
                        AudioRoutePicker().frame(width: 44, height: 44)
                    }
                }
            }
        }
    }

    private var content: (String, String, Color)? {
        switch state {
        case .unsupported: return ("exclamationmark.triangle", "Headphone motion isn't available on this device. Use a physical iPhone with AirPods Pro, AirPods Max or 3rd-gen AirPods.", .orange)
        case .denied: return ("hand.raised", "Motion access is off. Enable it for Head Goal in Settings > Privacy & Security > Motion & Fitness.", .red)
        case .waitingForHeadphones where !headphonesAreOutput:
            return ("airpods", "Your AirPods aren't connected to this iPhone. They may be in use by your Mac or iPad. Put them in your ears, then choose them below.", .orange)
        case .waitingForHeadphones:
            return ("airpods", "AirPods connected. Waiting for motion data; make sure they are in your ears.", .orange)
        case .idle, .streaming: return nil
        }
    }
}

/// System audio output picker, so the AirPods can be moved to this iPhone without leaving the app.
struct AudioRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
