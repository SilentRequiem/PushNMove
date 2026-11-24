import SwiftUI
import UIKit

/// Joystick presentation only. Grid movement continues through PlayerAction.
enum VisibleJoystickRules {
    static let size: CGFloat = 136
    static let thumbSize: CGFloat = 54
    static let maxTravel: CGFloat = 36

    static func direction(for translation: CGSize) -> GridDirection? {
        InvisibleTouchRules.direction(for: translation)
    }

    static func thumbOffset(for translation: CGSize) -> CGPoint {
        let distance = hypot(translation.width, translation.height)
        guard distance > 0 else { return .zero }
        let factor = min(1, maxTravel / distance)
        return CGPoint(
            x: translation.width * factor,
            y: translation.height * factor
        )
    }
}

/// A dedicated UIKit joystick captures one movement finger while SwiftUI
/// buttons on the other side can receive touches at the same time.
struct VisibleJoystickSurface: UIViewRepresentable {
    let enabled: Bool
    let onMove: (GridDirection) -> Void

    func makeUIView(context: Context) -> VisibleJoystickCaptureView {
        let surface = VisibleJoystickCaptureView()
        surface.onMove = onMove
        surface.setInputEnabled(enabled)
        return surface
    }

    func updateUIView(
        _ uiView: VisibleJoystickCaptureView,
        context: Context
    ) {
        uiView.onMove = onMove
        uiView.setInputEnabled(enabled)
    }

    static func dismantleUIView(
        _ uiView: VisibleJoystickCaptureView,
        coordinator: ()
    ) {
        uiView.cancelInput()
    }
}

final class VisibleJoystickCaptureView: UIView {
    var onMove: ((GridDirection) -> Void)?

    private let ring = UIView()
    private let thumb = UIView()
    private var inputEnabled = true
    private var activeTouch: UITouch?
    private var currentDirection: GridDirection?
    private var lastMovementAt: TimeInterval?
    private var tickTimer: Timer?
    private var currentOffset = CGPoint.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        accessibilityLabel = "Movement joystick"
        accessibilityHint = "Drag to move in four directions."
        accessibilityTraits = .allowsDirectInteraction

        ring.backgroundColor = UIColor(
            red: 0.10, green: 0.21, blue: 0.25, alpha: 0.65
        )
        ring.layer.borderColor = UIColor.systemMint.withAlphaComponent(0.80).cgColor
        ring.layer.borderWidth = 2.5
        ring.isUserInteractionEnabled = false
        addSubview(ring)

        thumb.backgroundColor = UIColor(
            red: 0.51, green: 0.94, blue: 0.80, alpha: 0.9
        )
        thumb.layer.borderColor = UIColor.white.withAlphaComponent(0.75).cgColor
        thumb.layer.borderWidth = 2
        thumb.layer.shadowColor = UIColor.black.cgColor
        thumb.layer.shadowOpacity = 0.22
        thumb.layer.shadowRadius = 5
        thumb.layer.shadowOffset = CGSize(width: 0, height: 3)
        thumb.isUserInteractionEnabled = false
        addSubview(thumb)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = min(bounds.width, bounds.height)
        ring.frame = CGRect(
            x: bounds.midX - size / 2,
            y: bounds.midY - size / 2,
            width: size,
            height: size
        )
        ring.layer.cornerRadius = size / 2

        let thumbSide = min(VisibleJoystickRules.thumbSize, size * 0.55)
        thumb.bounds = CGRect(
            x: 0, y: 0, width: thumbSide, height: thumbSide
        )
        thumb.layer.cornerRadius = thumbSide / 2
        thumb.center = CGPoint(
            x: bounds.midX + currentOffset.x,
            y: bounds.midY + currentOffset.y
        )
    }

    func setInputEnabled(_ enabled: Bool) {
        if inputEnabled && !enabled {
            cancelInput()
        }
        inputEnabled = enabled
        alpha = enabled ? 1 : 0.4
    }

    override func touchesBegan(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard inputEnabled, activeTouch == nil,
              let touch = touches.first else { return }
        activeTouch = touch
        lastMovementAt = nil
        updateDirection(for: touch)
        startTimerIfNeeded()
    }

    override func touchesMoved(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard inputEnabled, let activeTouch,
              touches.contains(activeTouch) else { return }
        updateDirection(for: activeTouch)
    }

    override func touchesEnded(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        if let activeTouch, touches.contains(activeTouch) {
            cancelInput()
        }
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        if let activeTouch, touches.contains(activeTouch) {
            cancelInput()
        }
    }

    func cancelInput() {
        activeTouch = nil
        currentDirection = nil
        lastMovementAt = nil
        tickTimer?.invalidate()
        tickTimer = nil

        currentOffset = .zero
        UIView.animate(
            withDuration: 0.20,
            delay: 0,
            usingSpringWithDamping: 0.66,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.thumb.center = CGPoint(
                x: self.bounds.midX,
                y: self.bounds.midY
            )
        }
    }

    private func updateDirection(for touch: UITouch) {
        let location = touch.location(in: self)
        let translation = CGSize(
            width: location.x - bounds.midX,
            height: location.y - bounds.midY
        )

        currentOffset = VisibleJoystickRules.thumbOffset(
            for: translation
        )
        thumb.layer.removeAllAnimations()
        thumb.center = CGPoint(
            x: bounds.midX + currentOffset.x,
            y: bounds.midY + currentOffset.y
        )

        let direction = VisibleJoystickRules.direction(
            for: translation
        )
        if direction != currentDirection {
            currentDirection = direction
            if let direction {
                let now = Date.timeIntervalSinceReferenceDate
                if InvisibleTouchRules.canStep(
                    last: lastMovementAt, now: now
                ) {
                    onMove?(direction)
                    lastMovementAt = now
                }
            }
        }
    }

    private func startTimerIfNeeded() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 0.04, repeats: true) {
            [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func tick() {
        guard inputEnabled, activeTouch != nil else {
            cancelInput()
            return
        }
        let now = Date.timeIntervalSinceReferenceDate
        if let currentDirection,
           InvisibleTouchRules.canStep(
                last: lastMovementAt,
                now: now
           ) {
            onMove?(currentDirection)
            lastMovementAt = now
        }
    }
}
