import SwiftUI

enum PushNMovePalette {
    static let ink = Color(red: 0.12, green: 0.16, blue: 0.22)
    static let parkGreen = Color(red: 0.20, green: 0.48, blue: 0.32)
    static let warmGold = Color(red: 0.95, green: 0.66, blue: 0.22)
    static let softSurface = Color(uiColor: .secondarySystemBackground)
}

struct PNMCardBackground: ViewModifier {
    let tint: Color

    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(
                tint.opacity(0.09),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(tint.opacity(0.18), lineWidth: 1)
            }
    }
}

struct PNMPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                PushNMovePalette.parkGreen.opacity(configuration.isPressed ? 0.72 : 1),
                in: Capsule()
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

struct PNMSectionTitle: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.headline.weight(.semibold))
            .foregroundStyle(PushNMovePalette.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    func pnmCard(tint: Color = PushNMovePalette.parkGreen) -> some View {
        modifier(PNMCardBackground(tint: tint))
    }
}
