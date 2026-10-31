//
//  PlayerState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation

/// Directions the player can move on the ground.
enum GridDirection: Codable, Equatable {
    case up
    case down
    case left
    case right
}

/// Tracks the player's position and facing direction.
struct PlayerState: Codable, Equatable {
    var column: Int
    var depth: Int
    var elevation: Int
    var facing: GridDirection
}

