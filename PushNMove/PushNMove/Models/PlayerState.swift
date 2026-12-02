//
//  PlayerState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation

/// Directions the player can move on the ground.
nonisolated enum GridDirection: Codable, Equatable, Hashable, Sendable {
    case up
    case down
    case left
    case right
}

/// Tracks the player's position and facing direction.
nonisolated struct PlayerState: Codable, Equatable, Sendable {
    var column: Int
    var depth: Int
    var elevation: Int
    var facing: GridDirection
    /// Runtime ground coordinates in grid units. Integer fields remain the
    /// compatibility projection used by puzzle rules and authored content.
    var preciseColumn: Float
    var preciseDepth: Float
    var facingAngle: Float

    init(
        column: Int,
        depth: Int,
        elevation: Int,
        facing: GridDirection,
        preciseColumn: Float? = nil,
        preciseDepth: Float? = nil,
        facingAngle: Float? = nil
    ) {
        self.column = column
        self.depth = depth
        self.elevation = elevation
        self.facing = facing
        self.preciseColumn = preciseColumn ?? Float(column)
        self.preciseDepth = preciseDepth ?? Float(depth)
        self.facingAngle = facingAngle ?? facing.angle
    }

    mutating func synchronizePrecisePosition() {
        preciseColumn = Float(column)
        preciseDepth = Float(depth)
        facingAngle = facing.angle
    }

    private enum CodingKeys: String, CodingKey {
        case column, depth, elevation, facing
        case preciseColumn, preciseDepth, facingAngle
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        column = try values.decode(Int.self, forKey: .column)
        depth = try values.decode(Int.self, forKey: .depth)
        elevation = try values.decode(Int.self, forKey: .elevation)
        facing = try values.decode(GridDirection.self, forKey: .facing)
        preciseColumn = try values.decodeIfPresent(Float.self, forKey: .preciseColumn)
            ?? Float(column)
        preciseDepth = try values.decodeIfPresent(Float.self, forKey: .preciseDepth)
            ?? Float(depth)
        facingAngle = try values.decodeIfPresent(Float.self, forKey: .facingAngle)
            ?? facing.angle
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(column, forKey: .column)
        try values.encode(depth, forKey: .depth)
        try values.encode(elevation, forKey: .elevation)
        try values.encode(facing, forKey: .facing)
    }
}

nonisolated extension GridDirection {
    var angle: Float {
        switch self {
        case .up: return .pi
        case .down: return 0
        case .left: return -.pi / 2
        case .right: return .pi / 2
        }
    }
}
