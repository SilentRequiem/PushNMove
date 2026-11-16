//
//  LevelGoal.swift
//  PushNMove
//
//  Created by Computer Science Swift on 11/16/26.
//



import Foundation

/// Defines the position a player must reach to finish a level.
struct LevelGoal: Equatable {
    let column: Int
    let depth: Int
    let elevation: Int

    /// Checks whether the player has reached the goal.
    func isReached(by player: PlayerState) -> Bool {
        player.column == column
            && player.depth == depth
            && player.elevation == elevation
    }
}
