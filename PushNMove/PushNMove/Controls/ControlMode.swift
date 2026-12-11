import SwiftUI

/// The on-screen control schemes, stored under the original preference key.
/// The retired "tapToMove" value no longer decodes, so saved preferences
/// fall back to the default (Invisible Touch).
enum GameControlMode: String, CaseIterable, Identifiable {
    case invisible = "invisible"
    case joystick = "joystick"
    case buttons = "buttons"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .invisible: return "Invisible Touch"
        case .joystick: return "Joystick + Buttons"
        case .buttons: return "Arrow Buttons"
        }
    }

    var accessibilityDescription: String {
        switch self {
        case .invisible: return "Drag on the left half of the screen to move. Tap the right half to jump; hold it to grab."
        case .joystick: return "Drag the analog stick to walk. Jump and Grab are separate buttons."
        case .buttons: return "Tap arrow buttons to step one cell at a time. Jump and Grab are separate buttons."
        }
    }
}

/// Shared timing and direction rules for analog movement input.
/// The gameplay rules remain in GameState.
nonisolated enum MovementInputRules {
    static let movementDeadZone: CGFloat = 18
    /// Deliberate puzzle steps: the first input is immediate,
    /// each later step while held is throttled to this interval.
    static let moveRepeatInterval: TimeInterval = 0.45

    static func direction(for translation: CGSize) -> GridDirection? {
        let x = translation.width
        let y = translation.height
        guard max(abs(x), abs(y)) >= movementDeadZone else { return nil }
        if abs(x) > abs(y) {
            return x > 0 ? .right : .left
        }
        return y < 0 ? .up : .down
    }

    static func shouldRepeat(last: TimeInterval, now: TimeInterval) -> Bool {
        now - last >= moveRepeatInterval
    }

    /// One immediate step per new input. Changing direction during the
    /// same hold cannot bypass the cadence.
    static func canStep(last: TimeInterval?, now: TimeInterval) -> Bool {
        guard let last else { return true }
        return shouldRepeat(last: last, now: now)
    }
}
