//
//  GameState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation
import Observation

/// Keeps track of the level, player, and current test target.
@Observable
final class GameState {

    static let maxPullDepth: UInt8 = 3

    var level: Level
    var player: PlayerState

    // Temporary target controls for testing different blocks.
    var selectedX = 2
    var selectedY = 2

    init() {
        level = Self.makePrototypeLevel()

        player = PlayerState(
            x: 2,
            y: 4,
            height: 0,
            facing: .up
        )
    }

    /// Reads the depth of the block currently selected.
    var selectedPullDepth: UInt8 {
        level.cell(
            x: selectedX,
            y: selectedY
        )?.pullDepth ?? 0
    }

    /// Moves the test target by one cell without leaving the board.
    func debugSelect(_ direction: GridDirection) {
        var nextX = selectedX
        var nextY = selectedY

        switch direction {
        case .up:
            nextY -= 1
        case .down:
            nextY += 1
        case .left:
            nextX -= 1
        case .right:
            nextX += 1
        }

        // Only existing blocks can be selected.
        guard let cell = level.cell(
            x: nextX,
            y: nextY
        ), cell.isOccupied else {
            return
        }

        selectedX = nextX
        selectedY = nextY
    }

    /// Applies a game action to the selected test block.
    func handle(_ action: PlayerAction) {
        guard var cell = level.cell(
            x: selectedX,
            y: selectedY
        ), cell.isOccupied else {
            return
        }

        switch action {
        case .pull:
            guard cell.pullDepth < Self.maxPullDepth else {
                return
            }
            cell.pullDepth += 1

        case .push:
            guard cell.pullDepth > 0 else {
                return
            }
            cell.pullDepth -= 1

        default:
            // Player movement and grabbing come next.
            return
        }

        // Store the change in the grid, not in RealityKit.
        level.setCell(
            x: selectedX,
            y: selectedY,
            cell: cell
        )
    }

    /// Creates the 5 by 5 level used to test the mechanics.
    private static func makePrototypeLevel() -> Level {
        var level = Level(width: 5, height: 5)

        for y in 0..<level.height {
            for x in 0..<level.width {
                let color = UInt8((x + y) % 4 + 1)

                level.setCell(
                    x: x,
                    y: y,
                    cell: .block(colorIndex: color)
                )
            }
        }

        level.setCell(
            x: 2,
            y: 2,
            cell: .block(
                colorIndex: 2,
                pullDepth: 1
            )
        )

        return level
    }
}


