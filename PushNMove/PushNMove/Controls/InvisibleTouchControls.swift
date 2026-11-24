import SwiftUI
import UIKit

enum GameControlMode: String, CaseIterable, Identifiable {
    case invisible = "invisible"
    case joystick = "joystick"
    case buttons = "buttons"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .invisible: return "Invisible Touch (Default)"
        case .joystick: return "Animated Joystick + Buttons"
        case .buttons: return "Classic Buttons (Testing)"
        }
    }
}

enum TouchRegion: Equatable {
    case movement
    case action
}

/// The gameplay rules remain in GameState. This only translates finger input
/// into the same PlayerAction values used by the existing buttons.
enum InvisibleTouchRules {
    static func region(for positionX: CGFloat, width: CGFloat) -> TouchRegion {
        positionX < width / 2 ? .movement : .action
    }

    static let movementDeadZone: CGFloat = 18
    static let holdDuration: TimeInterval = 0.28
    static let tapTravelLimit: CGFloat = 28
    // Deliberate puzzle steps. Also used by the animated joystick.
    // Keep the first touch responsive; throttle each later step.
    static let moveRepeatInterval: TimeInterval = 0.45

    static func direction(for translation: CGSize) -> GridDirection? {
        let x = translation.width
        let y = translation.height

        guard max(abs(x), abs(y)) >= movementDeadZone else {
            return nil
        }

        if abs(x) > abs(y) {
            return x > 0 ? .right : .left
        }
        return y < 0 ? .up : .down
    }

    static func isTap(duration: TimeInterval, travel: CGFloat) -> Bool {
        duration < holdDuration && travel <= tapTravelLimit
    }

    static func isHold(duration: TimeInterval) -> Bool {
        duration >= holdDuration
    }

    static func shouldRepeat(last: TimeInterval, now: TimeInterval) -> Bool {
        now - last >= moveRepeatInterval
    }

    /// One immediate step per new touch. Changing direction during that
    /// same touch cannot bypass the cadence.
    static func canStep(last: TimeInterval?, now: TimeInterval) -> Bool {
        guard let last else { return true }
        return shouldRepeat(last: last, now: now)
    }
}

/// A transparent UIKit surface handles two simultaneous fingers reliably.
/// Touches keep their starting half even when the fingers cross the midpoint.
struct InvisibleTouchSurface: UIViewRepresentable {
    let enabled: Bool
    let onAction: (PlayerAction) -> Void
    let isGrabbing: () -> Bool

    func makeUIView(context: Context) -> InvisibleTouchCaptureView {
        let surface = InvisibleTouchCaptureView()
        surface.onAction = onAction
        surface.isGrabbing = isGrabbing
        surface.setInputEnabled(enabled)
        return surface
    }

    func updateUIView(_ uiView: InvisibleTouchCaptureView, context: Context) {
        uiView.onAction = onAction
        uiView.isGrabbing = isGrabbing
        uiView.setInputEnabled(enabled)
    }

    static func dismantleUIView(
        _ uiView: InvisibleTouchCaptureView,
        coordinator: ()
    ) {
        uiView.cancelAllTouches()
    }
}

final class InvisibleTouchCaptureView: UIView {
    var onAction: ((PlayerAction) -> Void)?
    var isGrabbing: (() -> Bool)?

    private var inputEnabled = true
    private var leftTouch: UITouch?
    private var leftOrigin = CGPoint.zero
    private var heldDirection: GridDirection?
    private var lastMovementAt: TimeInterval?

    private var rightTouch: UITouch?
    private var rightOrigin = CGPoint.zero
    private var rightPressedAt: TimeInterval = 0
    private var rightTravel: CGFloat = 0
    private var rightDidHold = false

    private var tickTimer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        accessibilityElementsHidden = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        accessibilityElementsHidden = true
    }

    func setInputEnabled(_ enabled: Bool) {
        if !enabled && inputEnabled {
            cancelAllTouches()
        }
        inputEnabled = enabled
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard inputEnabled else { return }
        let now = Date.timeIntervalSinceReferenceDate

        for touch in touches {
            let location = touch.location(in: self)
            if InvisibleTouchRules.region(
                for: location.x, width: bounds.width
            ) == .movement {
                guard leftTouch == nil else { continue }
                leftTouch = touch
                leftOrigin = location
                heldDirection = nil
                lastMovementAt = nil
            } else {
                guard rightTouch == nil else { continue }
                rightTouch = touch
                rightOrigin = location
                rightPressedAt = now
                rightTravel = 0
                rightDidHold = false
            }
        }
        startTimerIfNeeded()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard inputEnabled else { return }

        if let touch = leftTouch, touches.contains(touch) {
            let position = touch.location(in: self)
            let translation = CGSize(
                width: position.x - leftOrigin.x,
                height: position.y - leftOrigin.y
            )
            let newDirection = InvisibleTouchRules.direction(for: translation)
            if newDirection != heldDirection {
                heldDirection = newDirection
                if let newDirection {
                    let now = Date.timeIntervalSinceReferenceDate
                    if InvisibleTouchRules.canStep(
                        last: lastMovementAt, now: now
                    ) {
                        onAction?(.move(newDirection))
                        lastMovementAt = now
                    }
                }
            }
        }

        if let touch = rightTouch, touches.contains(touch) {
            let location = touch.location(in: self)
            let dx = location.x - rightOrigin.x
            let dy = location.y - rightOrigin.y
            rightTravel = max(rightTravel, sqrt(dx * dx + dy * dy))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, cancelled: false)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, cancelled: true)
    }

    func cancelAllTouches() {
        if rightDidHold && (isGrabbing?() ?? false) {
            onAction?(.releaseGrab)
        }
        leftTouch = nil
        rightTouch = nil
        heldDirection = nil
        lastMovementAt = nil
        rightDidHold = false
        rightTravel = 0
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
        if let touch = leftTouch, touches.contains(touch) {
            leftTouch = nil
            heldDirection = nil
        }

        if let touch = rightTouch, touches.contains(touch) {
            let elapsed = Date.timeIntervalSinceReferenceDate - rightPressedAt

            if !cancelled && !rightDidHold &&
                InvisibleTouchRules.isHold(duration: elapsed) {
                // A slow end event should not turn a hold into a jump.
                rightDidHold = true
                onAction?(.grab)
            }

            if rightDidHold {
                if isGrabbing?() ?? false {
                    onAction?(.releaseGrab)
                }
            } else if !cancelled &&
                InvisibleTouchRules.isTap(duration: elapsed, travel: rightTravel) {
                onAction?(.jump)
            }

            rightTouch = nil
            rightDidHold = false
            rightTravel = 0
        }

        if leftTouch == nil && rightTouch == nil {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    private func startTimerIfNeeded() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 0.04, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func tick() {
        guard inputEnabled else {
            cancelAllTouches()
            return
        }

        let now = Date.timeIntervalSinceReferenceDate
        if rightTouch != nil && !rightDidHold &&
            InvisibleTouchRules.isHold(duration: now - rightPressedAt) {
            rightDidHold = true
            onAction?(.grab)
        }

        if leftTouch != nil, let heldDirection,
           InvisibleTouchRules.canStep(last: lastMovementAt, now: now) {
            onAction?(.move(heldDirection))
            lastMovementAt = now
        }
    }
}
