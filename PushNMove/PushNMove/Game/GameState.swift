//
//  GameState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//



import Foundation
import Observation

/// Holds the puzzle rules. RealityKit only displays the result.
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

    /// Finds a block at the player's height, directly ahead.
    var targetBlock: (x: Int, y: Int)? {
        guard player.facing == .up else {
            return nil
        }

        let row = level.height - 1 - player.elevation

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
        case .up: "Toward wall"
        case .down: "Away from wall"
        case .left: "Left"
        case .right: "Right"
        }
    }

    /// Every control method sends its actions here.
    func handle(_ action: PlayerAction) {
        switch action {
        case .move(let direction):
            move(direction)

        case .jump:
            jump()

        case .pull:
            changeBlock(pulling: true)

        case .push:
            changeBlock(pulling: false)

        case .grab:
            statusText = "Grab controls come after basic climbing."
        }
    }

    /// Calculates one grid step in the chosen direction.
    private func stepped(
        from position: PlayerState,
        toward direction: GridDirection
    ) -> PlayerState {
        var next = position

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

        return next
    }

    private func inBounds(_ position: PlayerState) -> Bool {
        (0..<level.width).contains(position.column)
            && (0...Self.maxPlayerDepth).contains(position.depth)
            && (0...level.height).contains(position.elevation)
    }

    /// Checks whether a block occupies the player's grid space.
    private func isBlocked(
        _ position: PlayerState,
        in board: Level
    ) -> Bool {
        let row = board.height - 1 - position.elevation

        guard let cell = board.cell(
            x: position.column,
            y: row
        ),
        cell.isOccupied else {
            return false
        }

        return position.depth <= Int(cell.pullDepth)
    }

    /// A block beneath the player can act as a platform.
    private func hasSupport(
        _ position: PlayerState,
        in board: Level
    ) -> Bool {
        // Ground level always has a floor.
        if position.elevation == 0 {
            return true
        }

        let rowBelow = board.height - position.elevation

        guard let cell = board.cell(
            x: position.column,
            y: rowBelow
        ),
        cell.isOccupied else {
            return false
        }

        return position.depth <= Int(cell.pullDepth)
    }

    /// Finds the highest safe surface below the player.
    private func landingHeight(
        for position: PlayerState,
        in board: Level
    ) -> Int? {
        for height in stride(
            from: position.elevation,
            through: 0,
            by: -1
        ) {
            var candidate = position
            candidate.elevation = height

            if !isBlocked(candidate, in: board)
                && hasSupport(candidate, in: board) {
                return height
            }
        }

        return nil
    }

    /// Walks one step, then applies gravity if support is lost.
    private func move(_ direction: GridDirection) {
        player.facing = direction

        var next = stepped(
            from: player,
            toward: direction
        )

        guard inBounds(next) else {
            statusText = "You reached the edge of the test area."
            return
        }

        guard !isBlocked(next, in: level) else {
            statusText = "A block is in the way."
            return
        }

        guard let landed = landingHeight(
            for: next,
            in: level
        ) else {
            statusText = "There is no safe place to move."
            return
        }

        let fell = landed < player.elevation

        next.elevation = landed
        player = next

        statusText = fell
            ? "You fell to a lower surface."
            : "Moved one grid step."
    }

    /// Jumps forward and up one step onto a reachable ledge.
    private func jump() {
        var next = stepped(
            from: player,
            toward: player.facing
        )

        next.elevation += 1

        guard inBounds(next),
              !isBlocked(next, in: level),
              hasSupport(next, in: level) else {
            statusText = "No reachable ledge in that direction."
            return
        }

        player = next
        statusText = "Jumped onto a ledge."
    }

    /// Moves a block and checks whether the player can still stand.
    private func changeBlock(pulling: Bool) {
        guard let target = targetBlock,
              var cell = level.cell(
                x: target.x,
                y: target.y
              ) else {
            statusText = "Face the wall and move next to a block."
            return
        }

        guard pulling ? canPull : canPush else {
            statusText = pulling
                ? "That block cannot be pulled farther."
                : "That block is already against the wall."
            return
        }

        let change = pulling ? 1 : -1

        var nextPlayer = player
        nextPlayer.depth += change

        cell.pullDepth = UInt8(
            Int(cell.pullDepth) + change
        )

        var nextLevel = level
        nextLevel.setCell(
            x: target.x,
            y: target.y,
            cell: cell
        )

        // Reject a move that would trap the player.
        guard inBounds(nextPlayer),
              !isBlocked(nextPlayer, in: nextLevel),
              let landed = landingHeight(
                for: nextPlayer,
                in: nextLevel
              ) else {
            statusText = "There isn't room to move that block."
            return
        }

        nextPlayer.elevation = landed

        level = nextLevel
        player = nextPlayer

        statusText = pulling
            ? "Pulled the block one step."
            : "Pushed the block one step."
    }

    /// Builds the original 5 by 5 test wall.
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
