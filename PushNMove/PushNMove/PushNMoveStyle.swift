import SwiftUI

/// A high-contrast dark palette used across the app.
enum PushNMovePalette {
    static let ink = Color(red: 0.12, green: 0.16, blue: 0.22)
    static let parkGreen = Color(red: 0.20, green: 0.48, blue: 0.32)
    static let warmGold = Color(red: 0.98, green: 0.74, blue: 0.30)
    static let accent = Color(red: 0.36, green: 0.84, blue: 0.70)
    static let background = Color(red: 0.06, green: 0.07, blue: 0.10)
    static let card = Color(red: 0.13, green: 0.15, blue: 0.20)
    static let cardRaised = Color(red: 0.18, green: 0.21, blue: 0.27)
    static let softSurface = Color(uiColor: .secondarySystemBackground)
}

struct PNMCardBackground: ViewModifier {
    let tint: Color

    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(
                tint.opacity(0.16),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(tint.opacity(0.35), lineWidth: 1)
            }
    }
}

/// Solid, readable button used for in-game controls.
struct PNMGameButtonStyle: ButtonStyle {
    var tint: Color = PushNMovePalette.cardRaised
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                tint.opacity(configuration.isPressed ? 0.7 : 1),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(.white.opacity(0.14), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.14), value: configuration.isPressed)
    }
}

extension View {
    func pnmCard(tint: Color = PushNMovePalette.parkGreen) -> some View {
        modifier(PNMCardBackground(tint: tint))
    }
}
