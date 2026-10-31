//
//  PushNMoveTests.swift
//  PushNMoveTests
//
//  Created by Computer Science Swift on 10/31/26.
//



import Testing
@testable import PushNMove

@MainActor
struct PushNMoveTests {

    @Test
    func movementUsesOneGridStep() {
        let game = GameState()

        game.handle(.move(.left))
        #expect(game.player.column == 1)

        game.handle(.move(.right))
        #expect(game.player.column == 2)

        game.handle(.move(.up))
        #expect(game.player.depth == 1)
    }

    @Test
    func playerCannotLeaveBoard() {
        let game = GameState()

        for _ in 0..<10 {
            game.handle(.move(.left))
        }

        #expect(game.player.column == 0)

        for _ in 0..<10 {
            game.handle(.move(.down))
        }

        #expect(
            game.player.depth == GameState.maxPlayerDepth
        )
    }

    @Test
    func playerCannotWalkThroughWall() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.move(.up))

        #expect(game.player.depth == 1)
        #expect(game.player.facing == .up)
    }

    @Test
    func targetRequiresCorrectFacing() {
        let game = GameState()

        game.handle(.move(.up))
        #expect(game.targetBlock?.x == 2)
        #expect(game.targetBlock?.y == 4)

        game.handle(.move(.down))
        #expect(game.targetBlock == nil)
    }

    @Test
    func pullingMovesPlayerAndBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.player.depth == 2)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)

        game.handle(.push)

        #expect(game.player.depth == 1)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
    }

    @Test
    func pulledBlockBlocksSidewaysMovement() {
        let game = GameState()

        game.level.setCell(
            x: 3,
            y: 4,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )

        game.handle(.move(.up))
        game.handle(.move(.right))

        #expect(game.player.column == 2)
        #expect(game.player.facing == .right)
    }

    @Test
    func pullDepthHasLimits() {
        let game = GameState()

        game.handle(.move(.up))

        for _ in 0..<10 {
            game.handle(.pull)
        }

        #expect(
            game.level.cell(x: 2, y: 4)?.pullDepth
            == GameState.maxPullDepth
        )

        for _ in 0..<10 {
            game.handle(.push)
        }

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
        #expect(game.player.depth == 1)
    }
    
    
    
    @Test
    func cannotJumpWithoutLedge() {
        let game = GameState()

        game.handle(.jump)

        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 2)
    }

    @Test
    func jumpingOntoPulledBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)

        #expect(game.player.elevation == 1)
        #expect(game.player.depth == 1)
        #expect(game.player.column == 2)
    }

    @Test
    func walkingOffLedgeCausesFall() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)
        game.handle(.move(.right))

        #expect(game.player.column == 3)
        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 1)
    }

    @Test
    func cannotJumpIntoAnotherBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)

        // Place an upper block in the landing space.
        game.level.setCell(
            x: 2,
            y: 3,
            cell: .block(
                colorIndex: 2,
                pullDepth: 1
            )
        )

        game.handle(.jump)

        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 2)
    }

    
    
}
