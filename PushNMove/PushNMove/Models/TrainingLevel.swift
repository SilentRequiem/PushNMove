//
//  TrainingLevel.swift
//  PushNMove
//
//  Created by Computer Science Swift on 11/16/26.
//



import Foundation

/// Information displayed in the level-selection menu.
struct TrainingLevel: Identifiable {
    let id: Int
    let title: String
    let description: String
}

enum LevelCatalog {

    static let levels: [TrainingLevel] = [
        TrainingLevel(
            id: 1,
            title: "The First Climb",
            description: "Pull blocks to make your first staircase."
        ),
        TrainingLevel(
            id: 2,
            title: "Together",
            description: "Connected blue blocks move as one group."
        ),
        TrainingLevel(
            id: 3,
            title: "Across the Ledge",
            description: "Move sideways across a ledge to reach the goal."
        ),
        TrainingLevel(
            id: 32,
            title: "Manhole Heights",
            description: "Jump into a colored opening to emerge at another height."
        ),
        TrainingLevel(
            id: 33,
            title: "Manhole Colors",
            description: "Two differently colored pairs connect separate routes."
        ),
        TrainingLevel(
            id: 34,
            title: "Blocked Exit",
            description: "A covered matching opening stays closed."
        ),
        TrainingLevel(
            id: 35,
            title: "Moving Manhole",
            description: "Pull its supporting block to move and expose the opening."
        ),
        TrainingLevel(
            id: 36,
            title: "Portal to the Flag",
            description: "Use a manhole to reach the final flag route."
        ),
        TrainingLevel(
            id: 37,
            title: "Pullout Power",
            description: "Step on the switch to fully extend its matching blocks."
        ),
        TrainingLevel(
            id: 38,
            title: "Two Colors",
            description: "Use two colored switches to build the complete route."
        ),
        TrainingLevel(
            id: 39,
            title: "One-to-Many",
            description: "One switch extends separate groups of the same color."
        ),
        TrainingLevel(
            id: 40,
            title: "Rising Switch",
            description: "Ride safely as the switch's own block extends."
        ),
        TrainingLevel(
            id: 41,
            title: "Switch the Portals",
            description: "Extend matching manholes, then portal to the flag."
        ),
        TrainingLevel(
            id: 42,
            title: "Back to Zero",
            description: "Jump on the floor switch to retract the puzzle."
        ),
        TrainingLevel(
            id: 43,
            title: "Reset Every Group",
            description: "One reset retracts several separated block groups."
        ),
        TrainingLevel(
            id: 44,
            title: "Try the Colors Again",
            description: "Reset both colors, then rebuild the route."
        ),
        TrainingLevel(
            id: 45,
            title: "Close the Portals",
            description: "Resetting retracts and closes exposed manholes."
        ),
        TrainingLevel(
            id: 46,
            title: "Gadget Recovery",
            description: "Recover, rebuild, and use the portal to reach the flag."
        ),
        TrainingLevel(
            id: 47,
            title: "Around the Side",
            description: "Expose a block, move beside it, and take a side grip."
        ),
        TrainingLevel(
            id: 48,
            title: "Side Push and Pull",
            description: "Use the side face to adjust depth in both directions."
        ),
        TrainingLevel(
            id: 49,
            title: "Side by Side",
            description: "Move a connected group while holding its exposed side."
        ),
        TrainingLevel(
            id: 50,
            title: "No Room to Push",
            description: "Approach the open side and recognize blocked clearance."
        ),
        TrainingLevel(
            id: 51,
            title: "Gadget Side Route",
            description: "Use a side grip while keeping a manhole route aligned."
        )
    ]

    /// The number shown to players: the level's position in the catalog
    /// (1, 2, 3, …). Stable internal IDs stay unchanged so saved progress
    /// and shared data keep working.
    static func displayNumber(for id: Int) -> Int {
        (levels.firstIndex { $0.id == id } ?? 0) + 1
    }

    static func title(for id: Int) -> String {
        levels.first(where: { $0.id == id })?.title
            ?? "Unknown Level"
    }

    static func objective(for id: Int) -> String {
        levels.first(where: { $0.id == id })?.description
            ?? "Reach the goal."
    }

    static func nextID(after id: Int) -> Int? {
        levels.first(where: { $0.id > id })?.id
    }

    /// Creates a fresh game whenever a level is selected.
    static func makeGame(for id: Int) -> GameState {
        switch id {
        case 2:
            return makeTogether()

        case 3:
            return makeAcrossTheLedge()
        case 32...36:
            return makeManholeTest(id: id)
        case 37...41:
            return makePulloutSwitchTest(id: id)
        case 42...46:
            return makeResetSwitchTest(id: id)
        case 47...51:
            return makeAdvancedInteractionTest(id: id)

        default:
            return GameState.firstPlayableLevel()
        }
    }

    private static func startingPlayer() -> PlayerState {
        PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )
    }

    /// Makes a basic wall with grey blocks.
    private static func makeWall() -> Level {
        var board = Level(width: 5, height: 2)

        for y in 0..<board.height {
            for x in 0..<board.width {
                board.setCell(
                    x: x,
                    y: y,
                    cell: .block(colorIndex: 0)
                )
            }
        }

        return board
    }

    /// Training 02 introduces connected block movement.
    private static func makeTogether() -> GameState {
        var board = makeWall()

        board.setCell(
            x: 2,
            y: 1,
            cell: .block(colorIndex: 2, groupID: 2)
        )

        board.setCell(
            x: 3,
            y: 1,
            cell: .block(colorIndex: 2, groupID: 2)
        )

        board.setCell(
            x: 2,
            y: 0,
            cell: .block(colorIndex: 1)
        )

        return GameState(
            level: board,
            start: startingPlayer(),
            goal: LevelGoal(
                column: 2,
                depth: 1,
                elevation: 2
            )
        )
    }

    /// Training 03 requires crossing a connected platform.
    private static func makeAcrossTheLedge() -> GameState {
        var board = Level(width: 5, height: 2)

        // These blocks create one wide lower platform.
        board.setCell(
            x: 2,
            y: 1,
            cell: .block(colorIndex: 2, groupID: 3)
        )

        board.setCell(
            x: 3,
            y: 1,
            cell: .block(colorIndex: 2, groupID: 3)
        )

        // The final ledge is one column to the right.
        board.setCell(
            x: 3,
            y: 0,
            cell: .block(colorIndex: 4)
        )

        return GameState(
            level: board,
            start: startingPlayer(),
            goal: LevelGoal(
                column: 3,
                depth: 1,
                elevation: 2
            )
        )
    }

    /// Development puzzles kept in the catalog until editor gadget tools land.
    private static func makeManholeTest(id: Int) -> GameState {
        var board = Level(width: 6, height: 5)
        let sourceRow = 4
        let destinationRow = 2
        board.setCell(
            x: 1, y: sourceRow,
            cell: .block(colorIndex: 1)
        )

        // The destination column is one connected movable group. Pulling its
        // bottom face exposes the higher manhole and its adjacent goal block.
        for row in destinationRow...sourceRow {
            board.setCell(x: 4, y: row, cell: .block(colorIndex: 2))
        }
        board.setCell(x: 5, y: destinationRow, cell: .block(colorIndex: 2))
        board.manholes = [
            Manhole(column: 1, row: sourceRow, colorIndex: 1),
            Manhole(column: 4, row: destinationRow, colorIndex: 1)
        ]

        if id == 33 {
            board.setCell(x: 0, y: sourceRow, cell: .block(colorIndex: 3))
            board.setCell(x: 2, y: sourceRow, cell: .block(colorIndex: 4))
            board.manholes += [
                Manhole(column: 0, row: sourceRow, colorIndex: 2),
                Manhole(column: 2, row: sourceRow, colorIndex: 2)
            ]
        }
        if id == 34 {
            // The retracted block above demonstrates destination obstruction;
            // pulling the manhole group one step exposes its top surface.
            board.setCell(x: 4, y: 1, cell: .block(colorIndex: 0))
        }

        return GameState(
            level: board,
            start: PlayerState(
                column: 1,
                depth: 2,
                elevation: 0,
                facing: .up
            ),
            goal: LevelGoal(column: 5, depth: 1, elevation: 3)
        )
    }

    /// Development puzzles for switch behavior. Every block begins retracted.
    private static func makePulloutSwitchTest(id: Int) -> GameState {
        var board = Level(width: 7, height: 3)
        let floorRow = 2
        let upperRow = 1

        board.setCell(x: 1, y: floorRow, cell: .block(colorIndex: id == 40 ? 1 : 0))
        board.setCell(x: 4, y: floorRow, cell: .block(colorIndex: 1))
        board.setCell(x: 5, y: floorRow, cell: .block(colorIndex: id == 38 ? 2 : 1))
        board.pulloutSwitches = [
            PulloutSwitch(column: 1, row: floorRow, colorIndex: 1)
        ]

        if id == 38 {
            board.setCell(x: 2, y: floorRow, cell: .block(colorIndex: 0))
            board.pulloutSwitches.append(
                PulloutSwitch(column: 2, row: floorRow, colorIndex: 2)
            )
        }

        if id == 39 {
            // A separate matching group confirms color-wide activation.
            board.setCell(x: 2, y: floorRow, cell: .block(colorIndex: 1))
        }

        var goalColumn = 5
        if id == 41 {
            board.setCell(x: 3, y: floorRow, cell: .block(colorIndex: 1))
            board.setCell(x: 5, y: upperRow, cell: .block(colorIndex: 1))
            board.setCell(x: 6, y: upperRow, cell: .block(colorIndex: 1))
            board.manholes = [
                Manhole(column: 3, row: floorRow, colorIndex: 2),
                Manhole(column: 5, row: upperRow, colorIndex: 2)
            ]
            goalColumn = 6
        }

        return GameState(
            level: board,
            start: PlayerState(
                column: 1,
                depth: 2,
                elevation: 0,
                facing: .up
            ),
            goal: LevelGoal(
                column: goalColumn,
                depth: 1,
                elevation: id == 41 ? 2 : 1
            )
        )
    }

    /// Development puzzles for the floor-mounted reset switch. Each begins at
    /// depth zero; players first alter the board, reset it, and rebuild.
    private static func makeResetSwitchTest(id: Int) -> GameState {
        let sourceID: Int
        switch id {
        case 43: sourceID = 39
        case 44: sourceID = 38
        case 45, 46: sourceID = 41
        default: sourceID = 37
        }

        let source = makePulloutSwitchTest(id: sourceID)
        var board = source.level
        // One walk and one jump from the common starting depth so the floor
        // switch stays visible inside the useful play area.
        board.resetSwitches = [ResetSwitch(column: 1, depth: 4)]

        if id == 46 {
            // A second color makes the recovery path combine every gadget type.
            board.setCell(x: 2, y: board.height - 1, cell: .block(colorIndex: 2))
            board.pulloutSwitches.append(
                PulloutSwitch(column: 2, row: board.height - 1, colorIndex: 2)
            )
        }

        return GameState(level: board, start: source.player, goal: source.goal)
    }

    /// Development puzzles for exposed-side interaction. The player must first
    /// pull the featured group from the front; authored depths remain zero.
    private static func makeAdvancedInteractionTest(id: Int) -> GameState {
        var board = Level(width: 6, height: 2)
        let lowerRow = board.height - 1
        board.setCell(x: 2, y: lowerRow, cell: .block(
            colorIndex: 2,
            groupID: id == 49 ? 49 : 0
        ))
        board.setCell(x: 4, y: lowerRow, cell: .block(colorIndex: 1))

        if id == 49 {
            board.setCell(x: 3, y: lowerRow, cell: .block(
                colorIndex: 2,
                groupID: 49
            ))
        }
        if id == 50 {
            // This neighbor demonstrates that character clearance, rather than
            // the selected group's depth limit, can stop a side push.
            board.setCell(x: 1, y: lowerRow, cell: .block(colorIndex: 3))
        }
        if id == 51 {
            board.setCell(x: 5, y: 0, cell: .block(colorIndex: 1))
            board.manholes = [
                Manhole(column: 2, row: lowerRow, colorIndex: 3),
                Manhole(column: 5, row: 0, colorIndex: 3)
            ]
        }

        return GameState(
            level: board,
            start: PlayerState(
                column: 2,
                depth: 2,
                elevation: 0,
                facing: .up
            ),
            goal: LevelGoal(column: 4, depth: 1, elevation: 1)
        )
    }
}
