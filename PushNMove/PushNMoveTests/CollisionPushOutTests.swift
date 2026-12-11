import Foundation
import simd
import Testing
@testable import PushNMove

/// Covers the "stuck inside a block" bug from device testing: dropping off
/// the top of the wall onto a pulled block below used to land the
/// character inside the wall block above it, after which every move was
/// blocked.
struct CollisionPushOutTests {
    /// The wall's top block stays put; the block under it is pulled out one
    /// step, like Level 1 after its first pull.
    static func ledgeLevel() -> Level {
        var level = Level(width: 3, height: 2)
        level.setCell(x: 1, y: 0, cell: .block(colorIndex: 1, pullDepth: 0))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 2, pullDepth: 1))
        return level
    }

    static func bodyIsClear(of level: Level, _ player: PlayerState) -> Bool {
        let radius = GameState.continuousCollisionRadius
        let row = level.height - 1 - player.elevation
        guard row >= 0 else { return true }
        for column in 0..<level.width {
            guard let cell = level.cell(x: column, y: row), cell.isOccupied else { continue }
            let minimum = SIMD2<Float>(Float(column) - 0.5, -0.5)
            let maximum = SIMD2<Float>(Float(column) + 0.5, Float(cell.pullDepth) + 0.5)
            let position = SIMD2<Float>(player.preciseColumn, player.preciseDepth)
            if simd_distance(position, simd_clamp(position, minimum, maximum)) < radius - 0.001 {
                return false
            }
        }
        return true
    }

    @Test func steppingOffTheTopLandsOutsideTheWallBlock() {
        let level = Self.ledgeLevel()
        let game = GameState(
            level: level,
            start: PlayerState(column: 1, depth: 0, elevation: 2, facing: .down)
        )
        // Walk toward the camera until the character steps off the top.
        game.beginContinuousMovement()
        for _ in 0..<40 where !game.isAirborne {
            game.updateContinuousMovement(DirectionalInput(x: 0, y: -1), deltaTime: 0.02)
        }
        #expect(game.isAirborne)
        // Let go of the stick, as a player does when they start to fall.
        for _ in 0..<200 where game.isAirborne {
            game.updateAirborneMovement(input: .zero, deltaTime: 0.01)
        }
        #expect(!game.isAirborne)
        #expect(game.player.elevation == 1)
        #expect(Self.bodyIsClear(of: game.level, game.player))

        // And the character can walk on, instead of being stuck.
        let before = game.player
        game.beginContinuousMovement()
        game.updateContinuousMovement(DirectionalInput(x: 0.3, y: -1), deltaTime: 0.05)
        #expect(game.player != before)
    }

    @Test func aCharacterInsideABlockIsPushedToTheNearestFreeSpot() {
        var level = Level(width: 3, height: 1)
        level.setCell(x: 1, y: 0, cell: .block(colorIndex: 1, pullDepth: 0))
        let game = GameState(
            level: level,
            start: PlayerState(
                column: 1, depth: 0, elevation: 0, facing: .up,
                preciseColumn: 1, preciseDepth: 0.55, facingAngle: .pi
            )
        )
        #expect(!Self.bodyIsClear(of: level, game.player))
        #expect(game.pushOutOfBlocks(height: 0))
        #expect(Self.bodyIsClear(of: level, game.player))
        // Straight out from the face, not sideways around the block.
        #expect(abs(game.player.preciseColumn - 1) < 0.001)
        #expect(game.player.depth == 1)
    }

    @Test func walkingStartsByLeavingAnOverlappedBlock() {
        var level = Level(width: 3, height: 1)
        level.setCell(x: 1, y: 0, cell: .block(colorIndex: 1, pullDepth: 0))
        let game = GameState(
            level: level,
            start: PlayerState(
                column: 1, depth: 0, elevation: 0, facing: .up,
                preciseColumn: 1, preciseDepth: 0.55, facingAngle: .pi
            )
        )
        game.beginContinuousMovement()
        // Even pushing into the wall frees the character first.
        game.updateContinuousMovement(DirectionalInput(x: 0, y: 1), deltaTime: 0.02)
        #expect(Self.bodyIsClear(of: level, game.player))
    }

    @Test func rewindingAJumpKeepsItsHeightInSceneUnits() {
        let game = GameState(
            level: Level(width: 5, height: 1),
            start: PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        )
        #expect(game.beginAirborneJump(input: .zero))
        for _ in 0..<200 where game.isAirborne {
            game.updateAirborneMovement(input: .zero, deltaTime: 0.01)
        }
        guard let event = game.latestActionEvent else {
            Issue.record("Expected a jump event")
            return
        }
        let highest = event.forwardWaypoints.map(\.verticalOffset).max() ?? 0
        #expect(highest > 0)
        // A jump rises roughly one block; it must never be drawn as metres
        // of height (the bug that launched the model into the sky).
        #expect(highest <= BoardRenderer.blockSize * 2)
    }
}
