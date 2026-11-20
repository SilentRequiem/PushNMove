import UIKit

/// Keys used by the optional-feedback screen. All defaults are false.
enum HapticOptionKey {
    static let blockLimit = "PushNMove.haptics.blockLimit"
    static let movement = "PushNMove.haptics.movement"
    static let menus = "PushNMove.haptics.menus"
    static let editor = "PushNMove.haptics.editor"
    static let completion = "PushNMove.haptics.completion"
}

/// Device feedback is optional and never changes gameplay state.
@MainActor
enum HapticFeedback {
    static func selection(enabled: Bool) {
        guard enabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func action(enabled: Bool) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func blockLimit(enabled: Bool) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }

    static func success(enabled: Bool) {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning(enabled: Bool) {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
