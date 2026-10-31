//
//  LevelCell.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//

import Foundation

struct LevelCell: Codable, Equatable {
    var isOccupied: Bool
    var colorIndex: UInt8
    var pullDepth: UInt8

    static let empty = LevelCell(
        isOccupied: false,
        colorIndex: 0,
        pullDepth: 0
    )

    static func block(
        colorIndex: UInt8,
        pullDepth: UInt8 = 0
    ) -> LevelCell {
        LevelCell(
            isOccupied: true,
            colorIndex: colorIndex,
            pullDepth: pullDepth
        )
    }
}
