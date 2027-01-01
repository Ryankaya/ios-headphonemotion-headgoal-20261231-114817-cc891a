import SwiftUI

enum Theme {
    static let lime = Color(red: 0.78, green: 1.0, blue: 0.27)
    static let gold = Color(red: 1.0, green: 0.80, blue: 0.25)
    static let coral = Color(red: 1.0, green: 0.38, blue: 0.36)
    static let ink = Color(red: 0.04, green: 0.07, blue: 0.15)
    static let card = Color(red: 0.08, green: 0.12, blue: 0.23)

    /// A TV is seen from across the room, so fixed sizes grow there. Text styles already do.
    #if os(tvOS)
    static let scale: CGFloat = 1.9
    #else
    static let scale: CGFloat = 1
    #endif

    static func title(_ size: CGFloat) -> Font { display(size * scale) }
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .rounded) }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { MenuButton(configuration: configuration, isPrimary: true) }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { MenuButton(configuration: configuration, isPrimary: false) }
}

private struct MenuButton: View {
    let configuration: ButtonStyleConfiguration
    let isPrimary: Bool
    @Environment(\.isEnabled) private var isEnabled
    /// Only ever true on Apple TV, where it shows what the remote will press.
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .font(isPrimary ? .system(.title3, design: .rounded).weight(.heavy) : .system(.body, design: .rounded).weight(.bold))
            .foregroundStyle(isPrimary || isHighlighted ? Theme.ink : .white)
            .frame(maxWidth: .infinity, minHeight: (isPrimary ? 56 : 50) * min(Theme.scale, 1.5))
            .background(background, in: RoundedRectangle(cornerRadius: (isPrimary ? 18 : 16) * Theme.scale))
            .overlay(RoundedRectangle(cornerRadius: 18 * Theme.scale).stroke(.white, lineWidth: isPrimary && isHighlighted ? 6 : 0))
            .opacity(isEnabled ? 1 : isPrimary ? 0.5 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : isHighlighted ? 1.04 : 1)
            .animation(.easeOut(duration: 0.15), value: isHighlighted)
    }

    private var isHighlighted: Bool {
        #if os(tvOS)
        return isFocused
        #else
        return false
        #endif
    }

    private var background: Color {
        if isPrimary { return isEnabled ? Theme.lime : .gray }
        return isHighlighted ? .white : .white.opacity(configuration.isPressed ? 0.22 : 0.13)
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(22 * Theme.scale)
            .frame(maxWidth: 400 * Theme.scale)
            .background(Theme.card.opacity(0.96), in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.12)))
            .foregroundStyle(.white)
            .padding(20)
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

extension View {
    /// Apple TV: puts the remote's focus here as soon as `isReady` is true. Does nothing on iPhone.
    @ViewBuilder func focusedWhen(_ isReady: Bool) -> some View {
        #if os(tvOS)
        modifier(FocusWhenReady(isReady: isReady))
        #else
        self
        #endif
    }
}

#if os(tvOS)
private struct FocusWhenReady: ViewModifier {
    let isReady: Bool
    @FocusState private var isFocused: Bool
    func body(content: Content) -> some View {
        content.focused($isFocused).task(id: isReady) {
            // A button can't take focus until it has been drawn enabled.
            try? await Task.sleep(nanoseconds: 100_000_000)
            if isReady { isFocused = true }
        }
    }
}
#endif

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
