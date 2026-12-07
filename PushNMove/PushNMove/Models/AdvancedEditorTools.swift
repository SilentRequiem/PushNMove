import Foundation

enum EditorSelectionMode: String, CaseIterable, Hashable, Sendable {
    case cell
    case connectedColorGroup
    case rectangle
    case multiple
    case wholePuzzle
}

struct EditorRegionSelection: Equatable, Sendable {
    let cells: Set<GridCellPosition>
    let mode: EditorSelectionMode

    static let empty = EditorRegionSelection(cells: [], mode: .cell)

    var isEmpty: Bool { cells.isEmpty }

    static func make(mode: EditorSelectionMode, start: GridCellPosition, end: GridCellPosition, in level: Level) -> EditorRegionSelection {
        switch mode {
        case .cell:
            return EditorRegionSelection(cells: [start], mode: mode)
        case .connectedColorGroup:
            return EditorRegionSelection(cells: Set(level.connectedGroup(atX: start.x, y: start.y)), mode: mode)
        case .rectangle, .multiple:
            let minX = min(start.x, end.x)
            let maxX = max(start.x, end.x)
            let minY = min(start.y, end.y)
            let maxY = max(start.y, end.y)
            let cells = (minY...maxY).flatMap { y in (minX...maxX).map { GridCellPosition(x: $0, y: y) } }
                .filter { level.index(x: $0.x, y: $0.y) != nil }
            return EditorRegionSelection(cells: Set(cells), mode: mode)
        case .wholePuzzle:
            return EditorRegionSelection(
                cells: Set((0..<level.height).flatMap { y in (0..<level.width).map { GridCellPosition(x: $0, y: y) } }),
                mode: mode
            )
        }
    }
}

enum EditorTransform: Sendable {
    case move(dx: Int, dy: Int)
    case horizontalFlip
    case verticalFlip
    case rotateClockwise
}

enum EditorTransformError: Equatable, Error, Sendable {
    case emptySelection
    case outOfBounds
    case invalidGadgetTransformation
}

struct EditorClipboardPayload: Equatable, Sendable {
    let width: Int
    let height: Int
    let cells: [LevelCell]
    let palette: [LevelColor]
}

struct AdvancedEditorTools: Sendable {
    static func copy(selection: EditorRegionSelection, from level: Level) -> EditorClipboardPayload? {
        guard !selection.isEmpty else { return nil }
        let minX = selection.cells.map(\.x).min() ?? 0
        let maxX = selection.cells.map(\.x).max() ?? 0
        let minY = selection.cells.map(\.y).min() ?? 0
        let maxY = selection.cells.map(\.y).max() ?? 0
        let width = maxX - minX + 1
        let height = maxY - minY + 1
        let cells = (minY...maxY).flatMap { y in
            (minX...maxX).map { x in
                selection.cells.contains(GridCellPosition(x: x, y: y))
                    ? (level.cell(x: x, y: y) ?? .empty)
                    : .empty
            }
        }
        return EditorClipboardPayload(width: width, height: height, cells: cells, palette: level.palette)
    }

    static func transform(_ level: Level, selection: EditorRegionSelection, operation: EditorTransform) -> Result<Level, EditorTransformError> {
        guard !selection.isEmpty else { return .failure(.emptySelection) }
        let source = selection.cells
        let minX = source.map(\.x).min() ?? 0
        let maxX = source.map(\.x).max() ?? 0
        let minY = source.map(\.y).min() ?? 0
        let maxY = source.map(\.y).max() ?? 0
        func destination(_ cell: GridCellPosition) -> GridCellPosition {
            switch operation {
            case .move(let dx, let dy): GridCellPosition(x: cell.x + dx, y: cell.y + dy)
            case .horizontalFlip: GridCellPosition(x: minX + maxX - cell.x, y: cell.y)
            case .verticalFlip: GridCellPosition(x: cell.x, y: minY + maxY - cell.y)
            case .rotateClockwise: GridCellPosition(x: minX + (maxY - cell.y), y: minY + (cell.x - minX))
            }
        }
        let destinations = source.map(destination)
        guard destinations.allSatisfy({ level.index(x: $0.x, y: $0.y) != nil }) else {
            return .failure(.outOfBounds)
        }
        var updated = level
        for cell in source { updated.setCell(x: cell.x, y: cell.y, cell: .empty) }
        for (sourceCell, destinationCell) in zip(source, destinations) {
            if let value = level.cell(x: sourceCell.x, y: sourceCell.y) {
                updated.setCell(x: destinationCell.x, y: destinationCell.y, cell: value)
            }
        }
        return .success(updated)
    }

    static func symmetricCells(_ cell: GridCellPosition, width: Int, height: Int, horizontal: Bool, vertical: Bool) -> Set<GridCellPosition> {
        var result: Set<GridCellPosition> = [cell]
        if horizontal { result.insert(GridCellPosition(x: width - 1 - cell.x, y: cell.y)) }
        if vertical { result.insert(GridCellPosition(x: cell.x, y: height - 1 - cell.y)) }
        if horizontal && vertical { result.insert(GridCellPosition(x: width - 1 - cell.x, y: height - 1 - cell.y)) }
        return result
    }

    static func line(from start: GridCellPosition, to end: GridCellPosition) -> [GridCellPosition] {
        var points: [GridCellPosition] = []
        var x = start.x
        var y = start.y
        let dx = abs(end.x - start.x)
        let sx = start.x < end.x ? 1 : -1
        let dy = -abs(end.y - start.y)
        let sy = start.y < end.y ? 1 : -1
        var error = dx + dy
        while true {
            points.append(GridCellPosition(x: x, y: y))
            if x == end.x && y == end.y { return points }
            let doubleError = 2 * error
            if doubleError >= dy { error += dy; x += sx }
            if doubleError <= dx { error += dx; y += sy }
        }
    }
}
