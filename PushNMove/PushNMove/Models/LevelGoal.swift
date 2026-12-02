//
//  LevelGoal.swift
//  PushNMove
//
//  Created by Computer Science Swift on 11/16/26.
//



import Foundation

/// Defines the position a player must reach to finish a level.
nonisolated struct LevelGoal: Equatable, Sendable {
    let column: Int
    let depth: Int
    let elevation: Int

    /// Checks whether the player has reached the goal.
    func isReached(by player: PlayerState) -> Bool {
        player.column == column
            && player.depth == depth
            && player.elevation == elevation
    }

    /// The same authored support cell anchors the rendered pennant and
    /// determines its current reachable grid position.
    func flagBlockCell(in level: Level) -> GridCellPosition? {
        guard elevation > 0 else { return nil }
        let row = level.height - elevation
        guard let block = level.cell(x: column, y: row),
              block.isOccupied else {
            return nil
        }
        return GridCellPosition(x: column, y: row)
    }

    /// The pole is hidden at depth zero. After pulling the goal block,
    /// it stands at the OUTERMOST supported depth, not its original depth.
    func isAtRaisedFlag(by player: PlayerState, in level: Level) -> Bool {
        guard let cell = flagBlockCell(in: level),
              let block = level.cell(x: cell.x, y: cell.y),
              block.pullDepth > 0 else {
            return false
        }

        return player.column == column
            && player.elevation == elevation
            && player.depth == Int(block.pullDepth)
    }
}
