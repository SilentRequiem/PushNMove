import SwiftUI
import UIKit

/// Joystick presentation and normalized analog input conversion.
enum VisibleJoystickRules {
    static let size: CGFloat = 136
    static let thumbSize: CGFloat = 54
    static let maxTravel: CGFloat = 36

    static func direction(for translation: CGSize) -> GridDirection? {
        InvisibleTouchRules.direction(for: translation)
    }

    static func input(
        for translation: CGSize,
        sensitivity: Double = 1.0,
        deadZone: Double = 0.25
    ) -> DirectionalInput {
        DirectionalInput(
            translation: translation,
            radius: maxTravel,
            deadZone: maxTravel * CGFloat(deadZone),
            sensitivity: CGFloat(sensitivity)
        )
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
    let sensitivity: Double
    let deadZone: Double
    let reducedMotion: Bool
    let onMove: (DirectionalInput, ContinuousInputPhase, TimeInterval) -> Void

    func makeUIView(context: Context) -> VisibleJoystickCaptureView {
        let surface = VisibleJoystickCaptureView()
        surface.onMove = onMove
        surface.sensitivity = sensitivity
        surface.deadZone = deadZone
        surface.reducedMotion = reducedMotion
        surface.setInputEnabled(enabled)
        return surface
    }

    func updateUIView(
        _ uiView: VisibleJoystickCaptureView,
        context: Context
    ) {
        uiView.onMove = onMove
        uiView.sensitivity = sensitivity
        uiView.deadZone = deadZone
        uiView.reducedMotion = reducedMotion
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
    var onMove: ((DirectionalInput, ContinuousInputPhase, TimeInterval) -> Void)?
    var sensitivity = ControlPreferences.defaultAnalogSensitivity
    var deadZone = ControlPreferences.defaultAnalogDeadZone
    var reducedMotion = false

    private let ring = UIView()
    private let thumb = UIView()
    private var inputEnabled = true
    private var activeTouch: UITouch?
    private var currentInput = DirectionalInput.zero
    private var lastTickAt: TimeInterval?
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
        accessibilityHint = "Drag to move in any direction."
        accessibilityTraits = .allowsDirectInteraction
        isAccessibilityElement = true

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
        lastTickAt = Date.timeIntervalSinceReferenceDate
        onMove?(.zero, .began, 0)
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
            onMove?(.zero, .ended, 0)
            self.activeTouch = nil
            cancelInput()
        }
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        if let activeTouch, touches.contains(activeTouch) {
            onMove?(.zero, .cancelled, 0)
            self.activeTouch = nil
            cancelInput()
        }
    }

    func cancelInput() {
        let wasActive = activeTouch != nil
        activeTouch = nil
        if wasActive {
            onMove?(.zero, .cancelled, 0)
        }
        currentInput = .zero
        lastTickAt = nil
        tickTimer?.invalidate()
        tickTimer = nil

        currentOffset = .zero
        guard !reducedMotion else {
            thumb.center = CGPoint(x: bounds.midX, y: bounds.midY)
            return
        }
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

        currentInput = VisibleJoystickRules.input(
            for: translation,
            sensitivity: sensitivity,
            deadZone: deadZone
        )
    }

    private func startTimerIfNeeded() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) {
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
        let previous = lastTickAt ?? now
        lastTickAt = now
        onMove?(currentInput, .changed, min(max(now - previous, 0), 0.05))
    }
}
