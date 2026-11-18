import Foundation

enum EditorBrush: String, CaseIterable, Identifiable {
    case red, blue, green, yellow, gray, erase, goal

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
        }
    }

    var colorIndex: UInt8? {
        switch self {
        case .red: 1
        case .blue: 2
        case .green: 3
        case .yellow: 4
        case .gray: 0
        case .erase, .goal: nil
        }
    }
}

/// Editable working copy of a custom level.
struct LevelEditorDraft: Equatable {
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

        default:
            guard let color = brush.colorIndex else { return }
            level.setCell(
                x: x, y: y,
                cell: .block(colorIndex: color)
            )
        }
    }

    /// Basic structural checks, not a full puzzle solver.
    var canPlaytest: Bool {
        guard level.width == 5,
              level.height == 2,
              level.cell(x: goalColumn, y: 0)?.isOccupied == true else {
            return false
        }

        return (0..<level.width).contains {
            level.cell(x: $0, y: 1)?.isOccupied == true
        }
    }

    func makeGame() -> GameState {
        GameState(
            level: level,
            start: PlayerState(
                column: 2,
                depth: 2,
                elevation: 0,
                facing: .up
            ),
            goal: LevelGoal(
                column: goalColumn,
                depth: 1,
                elevation: 2
            )
        )
    }
}
