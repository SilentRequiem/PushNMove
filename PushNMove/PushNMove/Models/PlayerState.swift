//
//  PlayerState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//

import Foundation

enum GridDirection: Codable, Equatable {
    case up
    case down
    case left
    case right
}

struct PlayerState: Codable, Equatable {
    var x: Int
    var y: Int
    var height: Int
    var facing: GridDirection

    init(
        x: Int = 0,
        y: Int = 0,
        height: Int = 0,
        facing: GridDirection = .right
    ) {
        self.x = x
        self.y = y
        self.height = height
        self.facing = facing
    }
}
