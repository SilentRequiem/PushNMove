//
//  LevelCell.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation

/// Stores a block's appearance, group, and pull depth.
nonisolated struct LevelCell: Codable, Equatable, Sendable {
    var isOccupied: Bool
    var colorIndex: UInt8
    var pullDepth: UInt8
    var groupID: UInt8

    static let empty = LevelCell(
        isOccupied: false,
        colorIndex: 0,
        pullDepth: 0,
        groupID: 0
    )

    /// A group ID of zero means the block moves alone.
    static func block(
        colorIndex: UInt8,
        pullDepth: UInt8 = 0,
        groupID: UInt8 = 0
    ) -> LevelCell {
        LevelCell(
            isOccupied: true,
            colorIndex: colorIndex,
            pullDepth: pullDepth,
            groupID: groupID
        )
    }
}
