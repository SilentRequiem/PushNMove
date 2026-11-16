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

/// Identifies one cell on the level grid.
struct GridCellPosition: Hashable {
    let x: Int
    let y: Int
}

extension Level {

        /// Finds all touching cells in the same block group.
        func connectedGroup(
            atX x: Int,
            y: Int
        ) -> [GridCellPosition] {

            guard let startCell = cell(x: x, y: y),
                  startCell.isOccupied else {
                return []
            }

            let start = GridCellPosition(x: x, y: y)

            // Ungrouped blocks always move independently.
            guard startCell.groupID != 0 else {
                return [start]
            }

            var queue = [start]
            var visited: Set<GridCellPosition> = [start]
            var index = 0

            while index < queue.count {
                let current = queue[index]
                index += 1

                // Only horizontal and vertical neighbors count.
                let neighbors = [
                    GridCellPosition(x: current.x - 1, y: current.y),
                    GridCellPosition(x: current.x + 1, y: current.y),
                    GridCellPosition(x: current.x, y: current.y - 1),
                    GridCellPosition(x: current.x, y: current.y + 1)
                ]

                for next in neighbors {
                    guard !visited.contains(next),
                          let neighbor = cell(x: next.x, y: next.y),
                          neighbor.isOccupied,
                          neighbor.groupID == startCell.groupID,
                          neighbor.colorIndex == startCell.colorIndex else {
                        continue
                    }

                    visited.insert(next)
                    queue.append(next)
                }
            }

            return queue
        }
}
