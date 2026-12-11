import SwiftUI

/// Compact tutorial bar shown at the bottom of the game, in place of the
/// control guide. Only its buttons take touches, so drags and taps on the
/// rest of the bar still reach the invisible touch controls underneath.
struct TutorialHUD: View {
    let step: TutorialStep
    let stepNumber: Int
    let stepCount: Int
    let controlMode: GameControlMode
    let handedness: ControlHandedness
    let keyboardEnabled: Bool
    let keyboardBindings: [KeyboardGameplayAction: KeyboardBinding]
    let onRestart: () -> Void
    let onSkip: () -> Void

    @State private var showingDetails = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Step \(stepNumber) of \(stepCount)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(PushNMovePalette.warmGold)
                    Text(step.objective.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text(showingDetails ? step.message : TutorialHint.text(for: step.objective, mode: controlMode, handedness: handedness, keyboardEnabled: keyboardEnabled, keyboardBindings: keyboardBindings))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .allowsHitTesting(false)

            HStack(spacing: 4) {
                hudButton("info.circle", label: showingDetails ? "Hide details" : "Show details") {
                    showingDetails.toggle()
                }
                hudButton("arrow.counterclockwise", label: "Restart tutorial", action: onRestart)
                hudButton("forward.end", label: "Skip tutorial", action: onSkip)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(.black.opacity(0.6))
                .overlay(Capsule().stroke(PushNMovePalette.warmGold.opacity(0.5), lineWidth: 1))
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tutorial step \(stepNumber) of \(stepCount): \(step.objective.title)")
    }

    private func hudButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PushNMovePalette.warmGold)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// One short, control-specific instruction per tutorial objective.
enum TutorialHint {
    static func text(
        for objective: TutorialObjective,
        mode: GameControlMode,
        handedness: ControlHandedness,
        keyboardEnabled: Bool = false,
        keyboardBindings: [KeyboardGameplayAction: KeyboardBinding] = ControlPreferences.defaultKeyboardBindings
    ) -> String {
        if keyboardEnabled {
            let keyText: (KeyboardGameplayAction) -> String = { action in
                (keyboardBindings[action] ?? ControlPreferences.defaultKeyboardBindings[action]!).keys.map(\.title).joined(separator: " / ")
            }
            switch objective {
            case .move: return "Use \(keyText(.moveForward)), \(keyText(.moveBackward)), \(keyText(.moveLeft)) or \(keyText(.moveRight)) to move."
            case .grab, .sideInteraction: return "Press \(keyText(.grab)) to grab or release the block."
            case .extend: return "Hold \(keyText(.grab)) and move away from the wall to pull."
            case .climb, .manhole, .resetSwitch: return "Use \(keyText(.jump)) to jump and climb."
            case .rewind: return "Tap \(keyText(.rewind)) to undo; hold it to rewind."
            case .connectedGroup: return "Press \(keyText(.grab)) to move the connected group."
            case .pulloutSwitch: return "Move onto the matching switch."
            case .complete: return "Move to the flag to finish."
            }
        }
        let actionSide = handedness == .right ? "right" : "left"
        let moveSide = handedness == .right ? "left" : "right"
        let move: String, grab: String, jump: String
        switch mode {
        case .invisible:
            move = "Drag on the \(moveSide) side to walk"
            grab = "hold the \(actionSide) side"
            jump = "tap the \(actionSide) side"
        case .joystick:
            move = "Use the joystick to walk"
            grab = "tap Grab"
            jump = "tap Jump"
        case .buttons:
            move = "Use the arrow buttons to walk"
            grab = "tap Grab"
            jump = "tap Jump"
        }
        switch objective {
        case .move: return "\(move)."
        case .grab: return "Face the outlined block and \(grab)."
        case .extend: return "While holding, move away from the wall to pull."
        case .climb: return "Face the new step and \(jump) to climb."
        case .connectedGroup: return "Grab the blue piece. Every outlined cell moves."
        case .sideInteraction: return "Stand beside a pulled block and \(grab)."
        case .rewind: return "Tap the rewind button to undo, hold it to rewind."
        case .manhole: return "\(jump.prefix(1).uppercased() + jump.dropFirst()) into the colored opening."
        case .pulloutSwitch: return "Step onto the matching switch."
        case .resetSwitch: return "\(jump.prefix(1).uppercased() + jump.dropFirst()) on the floor switch."
        case .complete: return "Climb to the flag to finish."
        }
    }
}
