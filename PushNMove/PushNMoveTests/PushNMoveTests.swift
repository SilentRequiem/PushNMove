//
//  PushNMoveTests.swift
//  PushNMoveTests
//
//  Created by Computer Science Swift on 10/31/26.
//


import Testing
@testable import PushNMove

struct PushNMoveTests {

    @Test
    func pullChangesSelectedBlockOnly() {
        let game = GameState()

        let otherDepth = game.level.cell(
            x: 1,
            y: 1
        )?.pullDepth

        game.handle(.pull)

        #expect(game.selectedPullDepth == 2)
        #expect(
            game.level.cell(x: 1, y: 1)?.pullDepth
            == otherDepth
        )
    }

    @Test
    func selectionStaysInsideBoard() {
        let game = GameState()

        for _ in 0..<10 {
            game.debugSelect(.left)
        }

        #expect(game.selectedX == 0)

        for _ in 0..<10 {
            game.debugSelect(.up)
        }

        #expect(game.selectedY == 0)
    }

    @Test
    func pullDepthHasLimits() {
        let game = GameState()

        for _ in 0..<10 {
            game.handle(.pull)
        }

        #expect(
            game.selectedPullDepth == GameState.maxPullDepth
        )

        for _ in 0..<10 {
            game.handle(.push)
        }

        #expect(game.selectedPullDepth == 0)
    }
}

