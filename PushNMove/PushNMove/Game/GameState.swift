//
//  GameState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//



import Foundation
import Observation

/// Stores the current level and player information.
@Observable
final class GameState {

    static let maxPullDepth: UInt8 = 3

    var level: Level
    var player: PlayerState

    init() {
        level = Self.makePrototypeLevel()

        player = PlayerState(
            x: 2,
            y: 4,
            height: 0,
            facing: .up
        )
    }

    // The center block is our temporary test target.
    var centerPullDepth: UInt8 {
        level.cell(x: 2, y: 2)?.pullDepth ?? 0
    }

    /// Handles input without putting game rules inside the view.
    func handle(_ action: PlayerAction) {

        guard var cell = level.cell(x: 2, y: 2),
              cell.isOccupied else {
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
            // Movement and jumping come later.
            return
        }

        // Save the changed block back into the level grid.
        level.setCell(x: 2, y: 2, cell: cell)
    }

    /// Creates a small board for testing the pull mechanic.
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

        // Start the center block one step outward.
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

