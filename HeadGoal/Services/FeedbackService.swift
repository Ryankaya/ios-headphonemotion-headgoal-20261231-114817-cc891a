import UIKit

@MainActor
final class FeedbackService {
    static let shared = FeedbackService()
    func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    func header() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
