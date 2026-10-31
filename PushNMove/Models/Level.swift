//
//  Level.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//

import Foundation

struct Level: Codable, Equatable {
    var width: Int
    var height: Int
    var cells: [LevelCell]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.cells = Array(
            repeating: .empty,
            count: width * height
        )
    }

    func index(x: Int, y: Int) -> Int? {
        guard x >= 0,
              x < width,
              y >= 0,
              y < height else {
            return nil
        }

        return y * width + x
    }

    func cell(x: Int, y: Int) -> LevelCell? {
        guard let index = index(x: x, y: y) else {
            return nil
        }

        return cells[index]
    }

    mutating func setCell(
        x: Int,
        y: Int,
        cell: LevelCell
    ) {
        guard let index = index(x: x, y: y) else {
            return
        }

        cells[index] = cell
    }
}
