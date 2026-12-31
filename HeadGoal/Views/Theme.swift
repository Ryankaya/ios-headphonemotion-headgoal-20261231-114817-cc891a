import SwiftUI

enum Theme {
    static let lime = Color(red: 0.78, green: 1.0, blue: 0.27)
    static let gold = Color(red: 1.0, green: 0.80, blue: 0.25)
    static let coral = Color(red: 1.0, green: 0.38, blue: 0.36)
    static let ink = Color(red: 0.04, green: 0.07, blue: 0.15)
    static let card = Color(red: 0.08, green: 0.12, blue: 0.23)

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .rounded) }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .rounded).weight(.heavy))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(isEnabled ? Theme.lime : Color.gray, in: RoundedRectangle(cornerRadius: 18))
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded).weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(.white.opacity(configuration.isPressed ? 0.22 : 0.13), in: RoundedRectangle(cornerRadius: 16))
            .opacity(isEnabled ? 1 : 0.45)
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(22)
            .frame(maxWidth: 400)
            .background(Theme.card.opacity(0.96), in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.12)))
            .foregroundStyle(.white)
            .padding(20)
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

struct StarRow: View {
    let count: Int
    var size: CGFloat = 14
    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < count ? "star.fill" : "star")
                    .foregroundStyle(i < count ? Theme.gold : .white.opacity(0.3))
            }
        }
        .font(.system(size: size, weight: .bold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) of 3 stars")
    }
}
