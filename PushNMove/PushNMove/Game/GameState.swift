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
        let moveCount: Int
    }

    private var undoStack: [Snapshot] = []

    var canUndo: Bool {
        !undoStack.isEmpty
    }

    var historyCount: Int {
        undoStack.count
    }

    // Actual movement, jumps and block changes, excluding turns in place.
    private(set) var moveCount = 0

    
    
    var level: Level
    var player: PlayerState
    var statusText = "Move toward the wall to reach a block."

    
    private let initialLevel: Level
    private let initialPlayer: PlayerState

    let goal: LevelGoal?

    /// Checks whether the player has finished the current level.
    var isComplete: Bool {
        guard let goal else {
            return false
        }

        return goal.isReached(by: player)
    }

    init(
        level: Level? = nil,
        start: PlayerState? = nil,
        goal: LevelGoal? = nil
    ) {
        let startingLevel = level ?? Self.makePrototypeLevel()

        let startingPlayer = start ?? PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )

        self.level = startingLevel
        self.player = startingPlayer
        self.initialLevel = startingLevel
        self.initialPlayer = startingPlayer
        self.goal = goal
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
    
    
    /// Counts the blocks that would move with the current target.
    var targetGroupCount: Int {
        guard let target = targetBlock else {
            return 0
        }

        return level.connectedGroup(
            atX: target.x,
            y: target.y
        ).count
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
        
        
        // After winning, only Undo and Reset remain available.
        if isComplete {
            switch action {
            case .undo, .reset:
                break

            default:
                statusText = "Level complete. Undo or Reset to play again."
                return
            }
        }

        
        let before = Snapshot(
            level: level,
            player: player,
            moveCount: moveCount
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
            if level != before.level
                || player.column != before.player.column
                || player.depth != before.player.depth
                || player.elevation != before.player.elevation {
                moveCount += 1
            }

            undoStack.append(before)

            // Keep only the most recent 100 actions.
            if undoStack.count > Self.maxHistorySteps {
                undoStack.removeFirst()
            }
        }
        
        
        
        // Show the result after the action has been recorded.
        if isComplete {
            statusText = "Level complete! You reached the top."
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
        moveCount = previous.moveCount
        statusText = "Undid the last action."
    }

    
    /// Restores the starting state of the current level.
    private func reset() {
        level = initialLevel
        player = initialPlayer
        moveCount = 0

        undoStack.removeAll()
        statusText = "Level restarted."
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

    
    
    /// Checks whether an entire block group can move safely.
    private func candidate(
        forPull pulling: Bool
    ) -> (
        level: Level,
        player: PlayerState,
        groupCount: Int
    )? {

        guard let target = targetBlock,
              let targetCell = level.cell(
                x: target.x,
                y: target.y
              ) else {
            return nil
        }

        let group = level.connectedGroup(
            atX: target.x,
            y: target.y
        )

        guard !group.isEmpty,
              hasSupport(player, in: level),
              !isBlocked(player, in: level) else {
            return nil
        }

        // All blocks in a group must start at the same depth.
        guard group.allSatisfy({ position in
            level.cell(
                x: position.x,
                y: position.y
            )?.pullDepth == targetCell.pullDepth
        }) else {
            return nil
        }

        let change = pulling ? 1 : -1
        let newDepth = Int(targetCell.pullDepth) + change

        // One member reaching the limit stops the whole group.
        guard (0...Int(Self.maxPullDepth)).contains(newDepth) else {
            return nil
        }

        var nextLevel = level

        // Apply changes to a copy, not the live board.
        for position in group {
            guard var block = nextLevel.cell(
                x: position.x,
                y: position.y
            ) else {
                return nil
            }

            block.pullDepth = UInt8(newDepth)

            nextLevel.setCell(
                x: position.x,
                y: position.y,
                cell: block
            )
        }

        var nextPlayer = player
        nextPlayer.depth += change

        // The player must remain clear and supported afterward.
        guard inBounds(nextPlayer),
              !isBlocked(nextPlayer, in: nextLevel),
              hasSupport(nextPlayer, in: nextLevel) else {
            return nil
        }

        return (nextLevel, nextPlayer, group.count)
    }

    /// Moves the entire group or leaves everything unchanged.
    private func changeBlock(pulling: Bool) {
        guard let next = candidate(forPull: pulling) else {
            statusText = "The group needs room and solid footing."
            return
        }

        level = next.level
        player = next.player

        let action = pulling ? "Pulled" : "Pushed"
        let blockWord = next.groupCount == 1 ? "block" : "blocks"

        statusText = "\(action) \(next.groupCount) \(blockWord) one step."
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
        
        
        
        // Two connected red blocks for the grouping tests.
        level.setCell(
            x: 0,
            y: 4,
            cell: .block(colorIndex: 1)
        )

        level.setCell(
            x: 1,
            y: 4,
            cell: .block(colorIndex: 1)
        )

        // Separate nearby colors so the old tests remain independent.
        level.setCell(
            x: 1,
            y: 3,
            cell: .block(colorIndex: 0)
        )

        level.setCell(
            x: 2,
            y: 3,
            cell: .block(colorIndex: 4)
        )

        level.setCell(
            x: 3,
            y: 3,
            cell: .block(colorIndex: 0)
        )



        return level
    }
    
    
    /// Creates our first short climbing puzzle.
    static func firstPlayableLevel() -> GameState {
        var board = Level(width: 5, height: 2)

        for y in 0..<board.height {
            for x in 0..<board.width {
                let color = UInt8((x + y) % 4 + 1)

                board.setCell(
                    x: x,
                    y: y,
                    cell: .block(colorIndex: color)
                )
            }
        }

        let start = PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )

        // The goal sits above the upper center block.
        let goal = LevelGoal(
            column: 2,
            depth: 1,
            elevation: 2
        )

        return GameState(
            level: board,
            start: start,
            goal: goal
        )
    }

    
    
}
