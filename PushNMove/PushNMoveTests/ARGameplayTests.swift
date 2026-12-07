import Testing
@testable import PushNMove

struct ARGameplayTests {
    @Test func ARUsesTheAuthoritativeGameStateForMovementAndRewind() {
        let game = LevelCatalog.makeGame(for: 1)
        let before = game.player
        game.handle(.move(.right))
        #expect(game.player != before || game.statusText.isEmpty == false)
        _ = game.rewindOne()
        #expect(game.player == before)
    }

    @Test func continuousMovementAndAirborneMovementRemainAvailableToAR() {
        let game = LevelCatalog.makeGame(for: 1)
        game.beginContinuousMovement()
        game.updateContinuousMovement(DirectionalInput(x: 1, y: 0), deltaTime: 0.1)
        game.endContinuousMovement()
        #expect(!game.isAirborne)
        #expect(game.beginAirborneJump(input: DirectionalInput(x: 1, y: 0)) || !game.hasContextualJumpTarget)
    }

    @Test func ARResetUsesTheSameLevelAndClearsHistory() {
        let game = LevelCatalog.makeGame(for: 1)
        let level = game.level
        game.handle(.move(.right))
        game.resetLevel()
        #expect(game.level == level)
        #expect(game.moveCount == 0)
    }

    @Test func placementAdjustmentDoesNotChangeLogicalState() {
        var placement = ARPlacementStateMachine()
        _ = placement.apply(.surfaceDetected)
        _ = placement.apply(.place(ARBoardTransform(scale: 0.3)))
        let first = placement.transform
        _ = placement.apply(.beginAdjustment)
        _ = placement.apply(.updateTransform(first.changingScale(by: 2)))
        #expect(placement.isPlaced)
        #expect(placement.transform.scale != first.scale)
    }
}
