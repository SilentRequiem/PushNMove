//
//  Level.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation

nonisolated struct Level: Codable, Equatable, Sendable {
    var width: Int
    var height: Int
    var cells: [LevelCell]
    var manholes: [Manhole]
    var pulloutSwitches: [PulloutSwitch]
    var resetSwitches: [ResetSwitch]
    var palette: [LevelColor]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.cells = Array(
            repeating: .empty,
            count: width * height
        )
        self.manholes = []
        self.pulloutSwitches = []
        self.resetSwitches = []
        self.palette = LevelColor.legacy
    }

    private enum CodingKeys: String, CodingKey {
        case width, height, cells, manholes, pulloutSwitches, resetSwitches, palette
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        width = try container.decode(Int.self, forKey: .width)
        height = try container.decode(Int.self, forKey: .height)
        cells = try container.decode([LevelCell].self, forKey: .cells)
        manholes = try container.decodeIfPresent(
            [Manhole].self, forKey: .manholes
        ) ?? []
        pulloutSwitches = try container.decodeIfPresent(
            [PulloutSwitch].self, forKey: .pulloutSwitches
        ) ?? []
        resetSwitches = try container.decodeIfPresent(
            [ResetSwitch].self, forKey: .resetSwitches
        ) ?? []
        palette = LevelColorPalette.normalized(
            try container.decodeIfPresent([LevelColor].self, forKey: .palette)
                ?? LevelColor.legacy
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

nonisolated struct GridCellPosition: Hashable, Sendable {
    let x: Int
    let y: Int
}

nonisolated extension Level {

    /// Finds all edge-connected blocks of the same color.
    func connectedGroup(
        atX x: Int,
        y: Int
    ) -> [GridCellPosition] {
        guard let startCell = cell(x: x, y: y),
              startCell.isOccupied else {
            return []
        }

        let start = GridCellPosition(x: x, y: y)
        let targetColor = startCell.colorIndex

        var queue = [start]
        var visited: Set<GridCellPosition> = [start]
        var index = 0

        while index < queue.count {
            let current = queue[index]
            index += 1

            let neighbors = [
                GridCellPosition(
                    x: current.x - 1, y: current.y
                ),
                GridCellPosition(
                    x: current.x + 1, y: current.y
                ),
                GridCellPosition(
                    x: current.x, y: current.y - 1
                ),
                GridCellPosition(
                    x: current.x, y: current.y + 1
                )
            ]

            for next in neighbors {
                guard !visited.contains(next),
                      let neighbor = cell(
                        x: next.x,
                        y: next.y
                      ),
                      neighbor.isOccupied,
                      neighbor.colorIndex == targetColor else {
                    continue
                }

                visited.insert(next)
                queue.append(next)
            }
        }

        return queue
    }
}


struct BlockVisualRegion {
    let cells: [GridCellPosition]
    let colorIndex: UInt8
    let pullDepth: UInt8

    /// Number of outside edges that need an outline.
    var perimeterEdgeCount: Int {
        let members = Set(cells)
        var count = 0

        for cell in cells {
            let neighbors = [
                GridCellPosition(x: cell.x - 1, y: cell.y),
                GridCellPosition(x: cell.x + 1, y: cell.y),
                GridCellPosition(x: cell.x, y: cell.y - 1),
                GridCellPosition(x: cell.x, y: cell.y + 1)
            ]

            count += neighbors.filter {
                !members.contains($0)
            }.count
        }

        return count
    }
}

nonisolated extension Level {

    /// Groups connected cells for visual rendering.
    func visualRegions() -> [BlockVisualRegion] {
        var regions: [BlockVisualRegion] = []
        var visited = Set<GridCellPosition>()

        for y in 0..<height {
            for x in 0..<width {
                let start = GridCellPosition(x: x, y: y)

                guard !visited.contains(start),
                      let first = cell(x: x, y: y),
                      first.isOccupied else {
                    continue
                }

                var queue = [start]
                visited.insert(start)
                var index = 0

                while index < queue.count {
                    let current = queue[index]
                    index += 1

                    let neighbors = [
                        GridCellPosition(
                            x: current.x - 1, y: current.y
                        ),
                        GridCellPosition(
                            x: current.x + 1, y: current.y
                        ),
                        GridCellPosition(
                            x: current.x, y: current.y - 1
                        ),
                        GridCellPosition(
                            x: current.x, y: current.y + 1
                        )
                    ]

                    for next in neighbors {
                        guard !visited.contains(next),
                              let other = cell(
                                x: next.x, y: next.y
                              ),
                              other.isOccupied,
                              other.colorIndex == first.colorIndex,
                              other.pullDepth == first.pullDepth else {
                            continue
                        }

                        visited.insert(next)
                        queue.append(next)
                    }
                }

                regions.append(
                    BlockVisualRegion(
                        cells: queue,
                        colorIndex: first.colorIndex,
                        pullDepth: first.pullDepth
                    )
                )
            }
        }

        return regions
    }
}
