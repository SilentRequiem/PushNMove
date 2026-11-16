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
        )
    ]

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
}
