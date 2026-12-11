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

enum EditorPuzzleObject: String, CaseIterable, Identifiable {
    case goalFlag
    case manhole
    case pulloutSwitch
    case resetSwitch

    var id: String { rawValue }
    var title: String {
        switch self {
        case .goalFlag: "Goal Flag"
        case .manhole: "Manhole"
        case .pulloutSwitch: "Pullout Switch"
        case .resetSwitch: "Reset Switch"
        }
    }

    var symbol: String {
        switch self {
        case .goalFlag: "flag.fill"
        case .manhole: "circle.circle.fill"
        case .pulloutSwitch: "switch.2"
        case .resetSwitch: "arrow.counterclockwise.circle.fill"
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
    private(set) var goalRow: Int

    init() {
        let training = GameState.firstPlayableLevel()
        level = training.level
        goalColumn = training.goal?.column ?? 2
        goalRow = training.goal.flatMap { $0.flagBlockCell(in: training.level)?.y } ?? 0
    }

    init(level: Level, goalColumn: Int, goalRow: Int = 0) {
        self.level = level
        self.goalColumn = goalColumn
        self.goalRow = goalRow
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

        let rowOffset = newHeight - oldHeight
        resized.manholes = level.manholes.compactMap { manhole in
            let row = manhole.row + rowOffset
            guard (0..<newWidth).contains(manhole.column),
                  (0..<newHeight).contains(row),
                  resized.cell(x: manhole.column, y: row)?.isOccupied == true else { return nil }
            return Manhole(id: manhole.id, column: manhole.column, row: row, colorIndex: manhole.colorIndex)
        }
        resized.pulloutSwitches = level.pulloutSwitches.compactMap { pulloutSwitch in
            let row = pulloutSwitch.row + rowOffset
            guard (0..<newWidth).contains(pulloutSwitch.column),
                  (0..<newHeight).contains(row),
                  resized.cell(x: pulloutSwitch.column, y: row)?.isOccupied == true else { return nil }
            return PulloutSwitch(id: pulloutSwitch.id, column: pulloutSwitch.column, row: row, colorIndex: pulloutSwitch.colorIndex)
        }
        resized.resetSwitches = level.resetSwitches.filter {
            $0.column < newWidth && (1...GameState.maxPlayerDepth).contains($0.depth)
        }

        goalColumn = min(goalColumn, newWidth - 1)
        // Legacy goals are anchored to the top row. Generalized goals are
        // mounted to artwork and therefore move with its floor-relative row.
        if goalRow != 0 {
            goalRow = min(max(0, goalRow + newHeight - oldHeight), newHeight - 1)
        }

        if resized.cell(x: goalColumn, y: goalRow)?.isOccupied != true {
            resized.setCell(
                x: goalColumn, y: goalRow,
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
            // Preserve the original palette brush contract. Flexible goal
            // placement is exposed by the Goal Flag puzzle-object tool.
            guard y == 0 else { return }
            goalColumn = x
            goalRow = y

            // The goal must have a block beneath it.
            if level.cell(x: x, y: 0)?.isOccupied != true {
                level.setCell(
                    x: x, y: 0,
                    cell: .block(colorIndex: 4)
                )
            }

        case .erase:
            guard !(x == goalColumn && y == goalRow) else {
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
              (0..<level.height).contains(goalRow),
              level.cell(x: goalColumn, y: goalRow)?.isOccupied == true else {
            return false
        }

        guard gadgetValidationIssues.isEmpty else { return false }
        return (0..<level.width).contains {
            level.cell(x: $0, y: level.height - 1)?.isOccupied == true
        }
    }

    var gadgetValidationIssues: [String] {
        var issues: [String] = []
        let manholeGroups = Dictionary(grouping: level.manholes, by: \.colorIndex)
        if manholeGroups.values.contains(where: { $0.count != 2 }) {
            issues.append("Every manhole color needs exactly two endpoints.")
        }
        let mountedPositions = level.manholes.map { GridCellPosition(x: $0.column, y: $0.row) }
            + level.pulloutSwitches.map { GridCellPosition(x: $0.column, y: $0.row) }
        if Set(mountedPositions).count != mountedPositions.count {
            issues.append("Only one mounted puzzle object can occupy a block.")
        }
        if level.manholes.contains(where: { level.cell(x: $0.column, y: $0.row)?.isOccupied != true }) {
            issues.append("Every manhole must be attached to a block.")
        }
        if level.pulloutSwitches.contains(where: { pulloutSwitch in
            level.cell(x: pulloutSwitch.column, y: pulloutSwitch.row)?.isOccupied != true
                || !level.cells.contains(where: {
                    $0.isOccupied && $0.colorIndex == pulloutSwitch.colorIndex
                })
        }) {
            issues.append("Every pullout switch needs a block and a valid target color.")
        }
        if level.resetSwitches.contains(where: {
            !(0..<level.width).contains($0.column)
                || !(1...GameState.maxPlayerDepth).contains($0.depth)
        }) {
            issues.append("Every reset switch must be on a valid floor position.")
        }
        return issues
    }

    @discardableResult
    mutating func placePuzzleObject(
        _ object: EditorPuzzleObject,
        x: Int,
        y: Int,
        colorIndex: UInt8,
        resetDepth: Int
    ) -> String {
        switch object {
        case .goalFlag:
            guard level.cell(x: x, y: y)?.isOccupied == true else {
                return "Place the goal on an occupied block."
            }
            goalColumn = x
            goalRow = y
            return "Goal attached to column \(x + 1), row \(y + 1)."
        case .manhole:
            guard level.cell(x: x, y: y)?.isOccupied == true else {
                return "Manholes must be attached to occupied blocks."
            }
            guard !level.pulloutSwitches.contains(where: { $0.column == x && $0.row == y }) else {
                return "That block already has a pullout switch."
            }
            if let index = level.manholes.firstIndex(where: { $0.column == x && $0.row == y }) {
                level.manholes[index].colorIndex = colorIndex
                return "Manhole pair color updated."
            }
            level.manholes.append(Manhole(column: x, row: y, colorIndex: colorIndex))
            return "Manhole endpoint placed. Add a second endpoint with the same color."
        case .pulloutSwitch:
            guard level.cell(x: x, y: y)?.isOccupied == true else {
                return "Pullout switches must be attached to occupied blocks."
            }
            guard level.cells.contains(where: { $0.isOccupied && $0.colorIndex == colorIndex }) else {
                return "No blocks use that target color."
            }
            guard !level.manholes.contains(where: { $0.column == x && $0.row == y }) else {
                return "That block already has a manhole."
            }
            if let index = level.pulloutSwitches.firstIndex(where: { $0.column == x && $0.row == y }) {
                level.pulloutSwitches[index].colorIndex = colorIndex
            } else {
                level.pulloutSwitches.append(PulloutSwitch(column: x, row: y, colorIndex: colorIndex))
            }
            return "Pullout switch targets color \(colorIndex + 1)."
        case .resetSwitch:
            guard y == level.height - 1,
                  (1...GameState.maxPlayerDepth).contains(resetDepth) else {
                return "Reset switches use a bottom-row column and floor depth 1 through \(GameState.maxPlayerDepth)."
            }
            if let index = level.resetSwitches.firstIndex(where: { $0.column == x }) {
                level.resetSwitches[index].depth = resetDepth
            } else {
                level.resetSwitches.append(ResetSwitch(column: x, depth: resetDepth))
            }
            return "Reset switch placed at column \(x + 1), floor depth \(resetDepth)."
        }
    }

    @discardableResult
    mutating func removePuzzleObject(x: Int, y: Int) -> Bool {
        let oldCount = level.manholes.count + level.pulloutSwitches.count + level.resetSwitches.count
        level.manholes.removeAll { $0.column == x && $0.row == y }
        level.pulloutSwitches.removeAll { $0.column == x && $0.row == y }
        if y == level.height - 1 { level.resetSwitches.removeAll { $0.column == x } }
        return oldCount != level.manholes.count + level.pulloutSwitches.count + level.resetSwitches.count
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
                elevation: level.height - goalRow
            )
        )
    }

    @discardableResult
    mutating func applyAdvancedTransform(
        _ selection: EditorRegionSelection,
        operation: EditorTransform
    ) -> Result<Void, EditorTransformError> {
        let containsMountedGadget = selection.cells.contains { position in
            level.manholes.contains { $0.column == position.x && $0.row == position.y }
                || level.pulloutSwitches.contains { $0.column == position.x && $0.row == position.y }
                || (position.y == level.height - 1
                    && level.resetSwitches.contains { $0.column == position.x })
        }
        guard !containsMountedGadget else {
            return .failure(.invalidGadgetTransformation)
        }
        switch AdvancedEditorTools.transform(level, selection: selection, operation: operation) {
        case .success(let updated):
            let goalPosition = GridCellPosition(x: goalColumn, y: goalRow)
            if selection.cells.contains(goalPosition) {
                let minX = selection.cells.map(\.x).min() ?? goalColumn
                let maxX = selection.cells.map(\.x).max() ?? goalColumn
                let minY = selection.cells.map(\.y).min() ?? goalRow
                let maxY = selection.cells.map(\.y).max() ?? goalRow
                switch operation {
                case .move(let dx, let dy):
                    goalColumn += dx
                    goalRow += dy
                case .horizontalFlip:
                    goalColumn = minX + maxX - goalColumn
                case .verticalFlip:
                    goalRow = minY + maxY - goalRow
                case .rotateClockwise:
                    let oldColumn = goalColumn
                    goalColumn = minX + (maxY - goalRow)
                    goalRow = minY + (oldColumn - minX)
                }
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
