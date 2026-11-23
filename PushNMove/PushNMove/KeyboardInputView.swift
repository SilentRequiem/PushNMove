import SwiftUI
import UIKit

struct KeyboardInputView: UIViewRepresentable {
    let onAction: (PlayerAction) -> Void

    func makeUIView(context: Context) -> KeyboardResponderView {
        let view = KeyboardResponderView()
        view.onAction = onAction

        DispatchQueue.main.async {
            view.becomeFirstResponder()
        }

        return view
    }

    func updateUIView(_ uiView: KeyboardResponderView, context: Context) {
        uiView.onAction = onAction

        if !uiView.isFirstResponder {
            DispatchQueue.main.async {
                uiView.becomeFirstResponder()
            }
        }
    }
}

final class KeyboardResponderView: UIView {
    var onAction: ((PlayerAction) -> Void)?
    private var isRightShiftPressed = false

    override var canBecomeFirstResponder: Bool {
        true
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()

        if window != nil {
            becomeFirstResponder()
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handledPresses = Set<UIPress>()

        for press in presses {
            guard let key = press.key else {
                continue
            }

            if key.keyCode == .keyboardRightShift {
                isRightShiftPressed = true
                handledPresses.insert(press)
            } else if let action = action(for: key.keyCode) {
                onAction?(action)
                handledPresses.insert(press)
            }
        }

        let unhandledPresses = presses.subtracting(handledPresses)
        if !unhandledPresses.isEmpty {
            super.pressesBegan(unhandledPresses, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        updateRightShiftState(from: presses, isPressed: false)
        super.pressesEnded(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        updateRightShiftState(from: presses, isPressed: false)
        super.pressesCancelled(presses, with: event)
    }

    private func action(for keyCode: UIKeyboardHIDUsage) -> PlayerAction? {
        switch keyCode {
        case .keyboardW, .keyboardUpArrow:
            return isRightShiftPressed ? .push : .move(.up)
        case .keyboardS, .keyboardDownArrow:
            return isRightShiftPressed ? .pull : .move(.down)
        case .keyboardA, .keyboardLeftArrow:
            return .move(.left)
        case .keyboardD, .keyboardRightArrow:
            return .move(.right)
        case .keyboardSpacebar:
            return .jump
        default:
            return nil
        }
    }

    private func updateRightShiftState(
        from presses: Set<UIPress>,
        isPressed: Bool
    ) {
        if presses.contains(where: { $0.key?.keyCode == .keyboardRightShift }) {
            isRightShiftPressed = isPressed
        }
    }
}
