import SwiftUI

struct TapContextualControls: View {
    let isGrabbing: Bool
    let canGrab: Bool
    let canPush: Bool
    let canPull: Bool
    let hasBlockSelection: Bool
    let isUnreachable: Bool
    let handedness: ControlHandedness
    let controlScale: Double
    let controlOpacity: Double
    let onAction: (PlayerAction) -> Void
    let onCancelNavigation: () -> Void

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            if isUnreachable {
                Text("That destination can’t be reached safely.")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityLabel("Destination unreachable")
            }
            HStack(spacing: 10) {
                if isGrabbing {
                    actionButton("Release", systemImage: "hand.raised") {
                        onAction(.releaseGrab)
                    }
                    actionButton("Push", systemImage: "arrow.up") {
                        onAction(.push)
                    }
                    .disabled(!canPush)
                    actionButton("Pull", systemImage: "arrow.down") {
                        onAction(.pull)
                    }
                    .disabled(!canPull)
                } else if hasBlockSelection {
                    actionButton("Grab", systemImage: "hand.point.up.left") {
                        onAction(.grab)
                    }
                    .disabled(!canGrab)
                }

                actionButton("Jump", systemImage: "figure.jumprope") {
                    onAction(.jump)
                }
                .tint(.cyan)

                Button("Cancel", systemImage: "xmark") {
                    onCancelNavigation()
                }
                .buttonStyle(.bordered)
            }
            .padding(12)
            .background(.ultraThinMaterial, in: Capsule())
            // Keep contextual actions above the persistent moves/status HUD.
            // This is especially important for the mirrored left-handed layout.
            .padding(.bottom, 118)
        }
        .padding(.horizontal)
        .frame(
            maxWidth: .infinity,
            alignment: handedness == .right ? .trailing : .leading
        )
        .scaleEffect(controlScale, anchor: handedness == .right ? .bottomTrailing : .bottomLeading)
        .opacity(controlOpacity)
    }

    private func actionButton(
        _ title: LocalizedStringKey,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(.borderedProminent)
    }
}
