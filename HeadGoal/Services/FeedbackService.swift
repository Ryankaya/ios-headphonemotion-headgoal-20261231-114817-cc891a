import UIKit

enum FeedbackKind: String, Codable { case tap, header, success, warning }

/// Haptics. An Apple TV has none, so there they are passed on to the iPhone.
@MainActor
final class FeedbackService {
    static let shared = FeedbackService()
    #if os(tvOS)
    var forward: ((FeedbackKind) -> Void)?
    func play(_ kind: FeedbackKind) { forward?(kind) }
    #else
    func play(_ kind: FeedbackKind) {
        switch kind {
        case .tap: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .header: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }
    #endif
}
