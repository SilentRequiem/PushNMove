import Foundation

enum EditorBrush: String, CaseIterable, Identifiable {
    case red, blue, green, yellow, gray
    case erase, goal, bucket, eyedropper, hand, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .red: "Red"
        case .blue: "Blue"
        case .green: "Green"
        case .yellow: "Yellow"
        case .gray: "Gray"
        case .erase: "Erase"
        case .goal: "Goal"
        case .bucket: "Fill"
        case .eyedropper: "Pick Color"
        case .hand: "Pan"
        case .custom: "Custom Color"
        }
    }

    var colorIndex: UInt8? {
        switch self {
        case .red: 1
        case .blue: 2
        case .green: 3
        case .yellow: 4
        case .gray: 0
        case .erase, .goal, .bucket, .eyedropper, .hand, .custom: nil
        }
    }

    var supportsDragging: Bool {
        switch self {
        case .red, .blue, .green, .yellow, .gray, .erase: true
        case .goal, .bucket, .eyedropper, .hand, .custom: false
        }
    }

}

/// Editable working copy of a custom level.
struct LevelEditorDraft: Equatable {
    static let minWidth = 3
    static let maxWidth = 16
    static let minHeight = 2
    static let maxHeight = 16

    private(set) var level: Level
    private(set) var goalColumn: Int

    init() {
        let training = GameState.firstPlayableLevel()
        level = training.level
        goalColumn = training.goal?.column ?? 2
    }

    init(level: Level, goalColumn: Int) {
        self.level = level
        self.goalColumn = goalColumn
    }

    /// Keep existing artwork aligned to the floor when resizing.
    @discardableResult
    mutating func resize(width newWidth: Int, height newHeight: Int) -> Bool {
        guard (Self.minWidth...Self.maxWidth).contains(newWidth),
              (Self.minHeight...Self.maxHeight).contains(newHeight) else {
            return false
        }

        guard newWidth != level.width || newHeight != level.height else {
            return false
        }

        let oldHeight = level.height
        var resized = Level(width: newWidth, height: newHeight)
        resized.palette = level.palette
        let copiedWidth = min(newWidth, level.width)
        let copiedHeight = min(newHeight, oldHeight)

        for fromBottom in 0..<copiedHeight {
            let oldY = oldHeight - 1 - fromBottom
            let newY = newHeight - 1 - fromBottom

            for x in 0..<copiedWidth {
                if let cell = level.cell(x: x, y: oldY) {
                    resized.setCell(x: x, y: newY, cell: cell)
                }
            }
        }

        goalColumn = min(goalColumn, newWidth - 1)

        if resized.cell(x: goalColumn, y: 0)?.isOccupied != true {
            resized.setCell(
                x: goalColumn, y: 0,
                cell: .block(colorIndex: 4)
            )
        }

        level = resized
        return true
    }

    mutating func apply(_ brush: EditorBrush, x: Int, y: Int) {
        guard level.index(x: x, y: y) != nil else {
            return
        }

        switch brush {
        case .goal:
            guard y == 0 else { return }
            goalColumn = x

            // The goal must have a block beneath it.
            if level.cell(x: x, y: 0)?.isOccupied != true {
                level.setCell(
                    x: x, y: 0,
                    cell: .block(colorIndex: 4)
                )
            }

        case .erase:
            guard !(x == goalColumn && y == 0) else {
                return
            }
            level.setCell(x: x, y: y, cell: .empty)

        case .bucket, .eyedropper, .hand, .custom:
            // The editor handles these using fill and sample methods.
            break

        default:
            guard let color = brush.colorIndex else { return }

            let replacement = LevelCell.block(colorIndex: color)
            if level.cell(x: x, y: y) != replacement {
                level.setCell(x: x, y: y, cell: replacement)
            }
        }
    }

    mutating func apply(color: LevelColor, x: Int, y: Int) {
        guard level.index(x: x, y: y) != nil else { return }
        let index = LevelColorPalette.index(of: color, in: &level.palette)
        level.setCell(x: x, y: y, cell: .block(colorIndex: index))
    }

    /// Recolors a connected area. Empty cells are treated as one color.
    mutating func fill(colorIndex: UInt8, x: Int, y: Int) {
        guard let first = level.cell(x: x, y: y) else {
            return
        }

        if first.isOccupied && first.colorIndex == colorIndex {
            return
        }

        let start = GridCellPosition(x: x, y: y)
        var queue: [GridCellPosition] = [start]
        var visited: Set<GridCellPosition> = [start]
        var cursor = 0

        while cursor < queue.count {
            let current = queue[cursor]
            cursor += 1

            let neighbors = [
                GridCellPosition(x: current.x - 1, y: current.y),
                GridCellPosition(x: current.x + 1, y: current.y),
                GridCellPosition(x: current.x, y: current.y - 1),
                GridCellPosition(x: current.x, y: current.y + 1)
            ]

            for next in neighbors {
                guard !visited.contains(next),
                      let cell = level.cell(x: next.x, y: next.y),
                      cell.isOccupied == first.isOccupied,
                      (!first.isOccupied || cell.colorIndex == first.colorIndex)
                else {
                    continue
                }

                visited.insert(next)
                queue.append(next)
            }
        }

        for cell in queue {
            level.setCell(
                x: cell.x,
                y: cell.y,
                cell: .block(colorIndex: colorIndex)
            )
        }
    }
    mutating func fill(color: LevelColor, x: Int, y: Int) {
        let index = LevelColorPalette.index(of: color, in: &level.palette)
        fill(colorIndex: index, x: x, y: y)
    }

    /// Reads a cell's color without changing the board.
    func sampleBrush(x: Int, y: Int) -> EditorBrush? {
        guard let cell = level.cell(x: x, y: y) else {
            return nil
        }

        guard cell.isOccupied else {
            return .erase
        }

        switch cell.colorIndex {
        case 0: return .gray
        case 1: return .red
        case 2: return .blue
        case 3: return .green
        case 4: return .yellow
        default: return nil
        }
    }

    /// Basic structural checks, not a full puzzle solver.
    var canPlaytest: Bool {
        guard (Self.minWidth...Self.maxWidth).contains(level.width),
              (Self.minHeight...Self.maxHeight).contains(level.height),
              level.cells.count == level.width * level.height,
              (0..<level.width).contains(goalColumn),
              level.cell(x: goalColumn, y: 0)?.isOccupied == true else {
            return false
        }

        return (0..<level.width).contains {
            level.cell(x: $0, y: level.height - 1)?.isOccupied == true
        }
    }

    func makeGame() -> GameState {
        GameState(
            level: level,
            start: PlayerState(
                column: level.width / 2,
                depth: 2,
                elevation: 0,
                facing: .up
            ),
            goal: LevelGoal(
                column: goalColumn,
                depth: 1,
                elevation: level.height
            )
        )
    }

    @discardableResult
    mutating func applyAdvancedTransform(
        _ selection: EditorRegionSelection,
        operation: EditorTransform
    ) -> Result<Void, EditorTransformError> {
        switch AdvancedEditorTools.transform(level, selection: selection, operation: operation) {
        case .success(let updated):
            if case .horizontalFlip = operation,
               selection.cells.contains(GridCellPosition(x: goalColumn, y: 0)) {
                goalColumn = level.width - 1 - goalColumn
            }
            level = updated
            return .success(())
        case .failure(let error):
            return .failure(error)
        }
    }

    @discardableResult
    mutating func paste(_ payload: EditorClipboardPayload, at origin: GridCellPosition) -> Bool {
        let destinations = (0..<payload.height).flatMap { y in
            (0..<payload.width).map { x in GridCellPosition(x: origin.x + x, y: origin.y + y) }
        }
        guard destinations.allSatisfy({ level.index(x: $0.x, y: $0.y) != nil }) else { return false }
        for (index, cell) in payload.cells.enumerated() {
            let destination = destinations[index]
            level.setCell(x: destination.x, y: destination.y, cell: cell)
        }
        return true
    }
}
