//
//  GameState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation
import Observation

/// Holds the game rules. RealityKit only displays the result.
@Observable
final class GameState {

    static let maxPullDepth: UInt8 = 3
    static let maxPlayerDepth = 5

    var level: Level
    var player: PlayerState
    var statusText = "Move toward the wall to reach a block."

    init() {
        level = Self.makePrototypeLevel()
        player = PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )
    }

    /// Finds the bottom-row block directly in front of the player.
    var targetBlock: (x: Int, y: Int)? {
        guard player.facing == .up,
              level.height > 0 else {
            return nil
        }

        let row = level.height - 1

        guard let cell = level.cell(
            x: player.column,
            y: row
        ),
        cell.isOccupied,
        player.depth == Int(cell.pullDepth) + 1 else {
            return nil
        }

        return (player.column, row)
    }

    var targetPullDepth: UInt8? {
        guard let target = targetBlock else {
            return nil
        }

        return level.cell(
            x: target.x,
            y: target.y
        )?.pullDepth
    }

    var canPull: Bool {
        guard let depth = targetPullDepth else {
            return false
        }

        return depth < Self.maxPullDepth
            && player.depth < Self.maxPlayerDepth
    }

    var canPush: Bool {
        guard let depth = targetPullDepth else {
            return false
        }

        return depth > 0
    }

    var facingLabel: String {
        switch player.facing {
        case .up:
            "Toward wall"
        case .down:
            "Away from wall"
        case .left:
            "Left"
        case .right:
            "Right"
        }
    }

    /// All input methods use these same game rules.
    func handle(_ action: PlayerAction) {
        switch action {
        case .move(let direction):
            move(direction)

        case .pull:
            changeBlock(pulling: true)

        case .push:
            changeBlock(pulling: false)

        case .jump:
            statusText = "Jumping comes in the next checkpoint."

        case .grab:
            statusText = "Grab controls come after basic movement."
        }
    }

    /// Moves the player one grid step when the space is clear.
    private func move(_ direction: GridDirection) {
        var next = player
        next.facing = direction

        switch direction {
        case .up:
            next.depth -= 1
        case .down:
            next.depth += 1
        case .left:
            next.column -= 1
        case .right:
            next.column += 1
        }

        // The player can turn even when movement is blocked.
        player.facing = direction

        guard (0..<level.width).contains(next.column),
              (0...Self.maxPlayerDepth).contains(next.depth) else {
            statusText = "You reached the edge of the test area."
            return
        }

        // Do not let the player walk through a pulled block.
        if let cell = level.cell(
            x: next.column,
            y: level.height - 1
        ),
        cell.isOccupied,
        next.depth <= Int(cell.pullDepth) {
            statusText = "A block is in the way."
            return
        }

        player = next
        statusText = "Moved one grid step."
    }

    /// Pulls or pushes the block while the player follows it.
    private func changeBlock(pulling: Bool) {
        guard let target = targetBlock,
              var cell = level.cell(
                x: target.x,
                y: target.y
              ) else {
            statusText = "Face the wall and move next to a block."
            return
        }

        if pulling {
            guard canPull else {
                statusText = "That block cannot be pulled farther."
                return
            }

            cell.pullDepth += 1
            player.depth += 1
            statusText = "Pulled the block one step."
        } else {
            guard canPush else {
                statusText = "That block is already against the wall."
                return
            }

            cell.pullDepth -= 1
            player.depth -= 1
            statusText = "Pushed the block one step."
        }

        // Store the changed depth in our level grid.
        level.setCell(
            x: target.x,
            y: target.y,
            cell: cell
        )
    }

    /// Creates the same test wall used in earlier checkpoints.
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

        // Keep one block extended to show depth clearly.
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


