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

    
    static let maxHistorySteps = 100

    /// Saves the board and player before a successful action.
    private struct Snapshot {
        let level: Level
        let player: PlayerState
    }

    private var undoStack: [Snapshot] = []

    var canUndo: Bool {
        !undoStack.isEmpty
    }

    var historyCount: Int {
        undoStack.count
    }

    
    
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

    /// Finds a block in front of or beside the player.
    var targetBlock: (x: Int, y: Int)? {
        let row = level.height - 1 - player.elevation
        let targetColumn: Int

        switch player.facing {
        case .up:
            targetColumn = player.column

        case .left:
            targetColumn = player.column - 1

        case .right:
            targetColumn = player.column + 1

        case .down:
            return nil
        }

        guard let cell = level.cell(
            x: targetColumn,
            y: row
        ), cell.isOccupied else {
            return nil
        }

        if player.facing == .up {
            // Front grabs require standing one step ahead of the block.
            guard player.depth == Int(cell.pullDepth) + 1 else {
                return nil
            }
        } else {
            // Side grabs require an exposed side face.
            guard cell.pullDepth > 0,
                  player.depth >= 1,
                  player.depth <= Int(cell.pullDepth) else {
                return nil
            }
        }

        return (targetColumn, row)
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
        candidate(forPull: true) != nil
    }

    var canPush: Bool {
        candidate(forPull: false) != nil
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
    
    /// Handles an action and saves its previous state when something changes.
    func handle(_ action: PlayerAction) {
        let before = Snapshot(
            level: level,
            player: player
        )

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

        case .undo:
            undo()
            return

        case .reset:
            reset()
            return
        }

        // Failed actions do not change the saved history.
        if level != before.level || player != before.player {
            undoStack.append(before)

            // Keep only the most recent 100 actions.
            if undoStack.count > Self.maxHistorySteps {
                undoStack.removeFirst()
            }
        }
    }

    /// Restores the game state from before the last recorded action.
    private func undo() {
        guard let previous = undoStack.popLast() else {
            statusText = "Nothing to undo."
            return
        }

        level = previous.level
        player = previous.player
        statusText = "Undid the last action."
    }

    /// Restarts the prototype and clears its action history.
    private func reset() {
        level = Self.makePrototypeLevel()

        player = PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )

        undoStack.removeAll()
        statusText = "Move toward the wall to reach a block."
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

    
    /// Tests a block move without changing the current game.
    private func candidate(
        forPull pulling: Bool
    ) -> (level: Level, player: PlayerState)? {

        guard let target = targetBlock,
              var cell = level.cell(
                x: target.x,
                y: target.y
              ) else {
            return nil
        }

        // The player must already have solid footing.
        guard hasSupport(player, in: level),
              !isBlocked(player, in: level) else {
            return nil
        }

        let change = pulling ? 1 : -1
        let newDepth = Int(cell.pullDepth) + change

        guard (0...Int(Self.maxPullDepth)).contains(newDepth) else {
            return nil
        }

        // Front and side grabs both move the player along depth.
        var nextPlayer = player
        nextPlayer.depth += change

        cell.pullDepth = UInt8(newDepth)

        // Make a temporary level to test the new block position.
        var nextLevel = level
        nextLevel.setCell(
            x: target.x,
            y: target.y,
            cell: cell
        )

        // Reject the action if the player would collide or lose support.
        guard inBounds(nextPlayer),
              !isBlocked(nextPlayer, in: nextLevel),
              hasSupport(nextPlayer, in: nextLevel) else {
            return nil
        }

        return (nextLevel, nextPlayer)
    }

    /// Applies a block move only after every safety check passes.
    private func changeBlock(pulling: Bool) {

        guard let next = candidate(forPull: pulling) else {
            statusText = pulling
                ? "You need room and solid footing to pull."
                : "You need room and solid footing to push."
            return
        }

        // Commit both changes together.
        level = next.level
        player = next.player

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
