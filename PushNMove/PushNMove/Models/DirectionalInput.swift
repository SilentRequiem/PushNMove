import CoreGraphics
import Foundation
import simd

nonisolated struct DirectionalInput: Equatable, Sendable {
    let vector: SIMD2<Float>

    static let zero = DirectionalInput(vector: .zero)

    init(x: Float, y: Float, deadZone: Float = 0) {
        let raw = SIMD2<Float>(x, y)
        let length = simd_length(raw)
        guard length > deadZone, length > 0 else {
            vector = .zero
            return
        }
        let adjustedMagnitude = min(1, (length - deadZone) / max(0.0001, 1 - deadZone))
        vector = raw / length * adjustedMagnitude
    }

    init(vector: SIMD2<Float>) {
        let length = simd_length(vector)
        self.vector = length > 1 ? vector / length : vector
    }

    init(
        translation: CGSize,
        radius: CGFloat,
        deadZone: CGFloat,
        sensitivity: CGFloat = 1
    ) {
        guard radius > 0 else {
            self = .zero
            return
        }
        self.init(
            x: Float(translation.width / radius * sensitivity),
            y: Float(-translation.height / radius * sensitivity),
            deadZone: Float(deadZone / radius)
        )
    }

    var magnitude: Float { simd_length(vector) }
    var isActive: Bool { magnitude > 0 }

    /// World/grid depth grows away from the wall, opposite screen-space up.
    var gridVelocity: SIMD2<Float> { [vector.x, -vector.y] }

    var facingAngle: Float {
        atan2(vector.x, gridVelocity.y)
    }

    var nearestCardinal: GridDirection? {
        guard isActive else { return nil }
        if abs(vector.x) > abs(vector.y) {
            return vector.x > 0 ? .right : .left
        }
        return vector.y > 0 ? .up : .down
    }
}

nonisolated enum ContinuousInputPhase: Equatable, Sendable {
    case began
    case changed
    case ended
    case cancelled
}
