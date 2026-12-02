import SwiftUI

/// Separates tap from hold so one press can never trigger both behaviors.
struct RewindPressControl<Label: View>: View {
    let enabled: Bool
    let onTap: () -> Void
    let onHoldStart: () -> Void
    let onHoldEnd: () -> Void
    @ViewBuilder let label: () -> Label

    @State private var pressTask: Task<Void, Never>?
    @State private var isPressed = false
    @State private var didBeginHold = false

    var body: some View {
        label()
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.45)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in beginPressIfNeeded() }
                    .onEnded { _ in finishPress(cancelled: false) }
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Rewind")
            .accessibilityValue(enabled ? "Available" : "Unavailable")
            .accessibilityHint("Tap for one action or hold to rewind continuously.")
            .accessibilityAction {
                if enabled { onTap() }
            }
            .onDisappear { finishPress(cancelled: true) }
    }

    private func beginPressIfNeeded() {
        guard enabled, !isPressed else { return }
        isPressed = true
        didBeginHold = false
        pressTask = Task { @MainActor in
            try? await Task.sleep(
                for: .seconds(RewindPresentationController.holdThreshold)
            )
            guard !Task.isCancelled, isPressed else { return }
            didBeginHold = true
            onHoldStart()
        }
    }

    private func finishPress(cancelled: Bool) {
        guard isPressed else { return }
        isPressed = false
        pressTask?.cancel()
        pressTask = nil
        if didBeginHold {
            onHoldEnd()
        } else if !cancelled && enabled {
            onTap()
        }
        didBeginHold = false
    }
}
