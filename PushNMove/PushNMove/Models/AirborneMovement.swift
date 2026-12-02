import Foundation
import simd

nonisolated enum AirbornePhase: Equatable, Sendable {
    case rising
    case descending
}

/// Runtime-only state for deterministic airborne simulation. Puzzle geometry
/// and authored coordinates remain grid based.
nonisolated struct AirborneMovement: Equatable, Sendable {
    let launchPlayer: PlayerState
    let launchHeight: Float
    let launchedByJump: Bool
    var horizontalVelocity: SIMD2<Float>
    var verticalVelocity: Float
    var absoluteHeight: Float
    var phase: AirbornePhase
    var elapsed: TimeInterval

    var verticalOffset: Float {
        absoluteHeight - Float(launchPlayer.elevation)
    }
}
