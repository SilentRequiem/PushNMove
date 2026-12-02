//
//  PushNMoveTests.swift
//  PushNMoveTests
//
//  Created by Computer Science Swift on 10/31/26.
//



import Foundation
import CoreGraphics
import RealityKit
import Testing
@testable import PushNMove

@MainActor
struct PushNMoveTests {

    @Test
    func movementUsesOneGridStep() {
        let game = GameState()

        game.handle(.move(.left))
        #expect(game.player.column == 1)

        game.handle(.move(.right))
        #expect(game.player.column == 2)

        game.handle(.move(.up))
        #expect(game.player.depth == 1)
    }

    @Test
    func playerCannotLeaveBoard() {
        let game = GameState()

        for _ in 0..<10 {
            game.handle(.move(.left))
        }

        #expect(game.player.column == 0)

        for _ in 0..<10 {
            game.handle(.move(.down))
        }

        #expect(
            game.player.depth == GameState.maxPlayerDepth
        )
    }

    @Test
    func playerCannotWalkThroughWall() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.move(.up))

        #expect(game.player.depth == 1)
        #expect(game.player.facing == .up)
    }

    @Test
    func targetRequiresCorrectFacing() {
        let game = GameState()

        game.handle(.move(.up))
        #expect(game.targetBlock?.x == 2)
        #expect(game.targetBlock?.y == 4)

        game.handle(.move(.down))
        #expect(game.targetBlock == nil)
    }

    @Test
    func pullingMovesPlayerAndBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.player.depth == 2)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)

        game.handle(.push)

        #expect(game.player.depth == 1)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
    }

    @Test
    func pulledBlockBlocksSidewaysMovement() {
        let game = GameState()

        game.level.setCell(
            x: 3,
            y: 4,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )

        game.handle(.move(.up))
        game.handle(.move(.right))

        #expect(game.player.column == 2)
        #expect(game.player.facing == .right)
    }

    @Test
    func pullDepthHasLimits() {
        let game = GameState()

        game.handle(.move(.up))

        for _ in 0..<10 {
            game.handle(.pull)
        }

        #expect(
            game.level.cell(x: 2, y: 4)?.pullDepth
            == GameState.maxPullDepth
        )

        for _ in 0..<10 {
            game.handle(.push)
        }

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
        #expect(game.player.depth == 1)
    }
    
    
    
    @Test
    func cannotJumpWithoutLedge() {
        let game = GameState()

        game.handle(.jump)

        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 2)
    }

    @Test
    func jumpingOntoPulledBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)

        #expect(game.player.elevation == 1)
        #expect(game.player.depth == 1)
        #expect(game.player.column == 2)
    }

    @Test
    func walkingOffLedgeCausesFall() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)
        game.handle(.move(.right))

        #expect(game.player.column == 3)
        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 1)
    }

    @Test
    func cannotJumpIntoAnotherBlock() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)

        // Place an upper block in the landing space.
        game.level.setCell(
            x: 2,
            y: 3,
            cell: .block(
                colorIndex: 2,
                pullDepth: 1
            )
        )

        game.handle(.jump)

        #expect(game.player.elevation == 0)
        #expect(game.player.depth == 2)
    }

    @Test
    func unsafePullDoesNotDropPlayer() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)

        let oldPlayer = game.player
        let oldLevel = game.level

        #expect(!game.canPull)

        game.handle(.pull)

        #expect(game.player == oldPlayer)
        #expect(game.level == oldLevel)
    }

    @Test
    func supportedLedgeAllowsPull() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)

        // Extend the lower block to provide a foothold.
        game.level.setCell(
            x: 2,
            y: 4,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )

        #expect(game.canPull)

        game.handle(.pull)

        #expect(game.player.elevation == 1)
        #expect(game.player.depth == 2)
        #expect(game.level.cell(x: 2, y: 3)?.pullDepth == 1)

        // Another pull would go beyond the supporting ledge.
        #expect(!game.canPull)
    }

    @Test
    func sidePullMovesBlockAndPlayer() {
        let game = GameState()

        game.level.setCell(
            x: 2,
            y: 4,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )

        game.player = PlayerState(
            column: 1,
            depth: 1,
            elevation: 0,
            facing: .right
        )

        #expect(game.canPull)

        game.handle(.pull)

        #expect(game.player.column == 1)
        #expect(game.player.depth == 2)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 2)
    }

    @Test
    func cannotGrabFlushBlockFromSide() {
        let game = GameState()

        game.player = PlayerState(
            column: 1,
            depth: 1,
            elevation: 0,
            facing: .right
        )

        #expect(game.targetBlock == nil)
        #expect(!game.canPull)
    }

    @Test
    func sidePullRequiresFoothold() {
        let game = GameState()

        // The player's support only reaches depth 1.
        game.level.setCell(
            x: 1,
            y: 4,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )

        // The adjacent upper block can be grabbed from the side.
        game.level.setCell(
            x: 2,
            y: 3,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )

        game.player = PlayerState(
            column: 1,
            depth: 1,
            elevation: 1,
            facing: .right
        )

        let oldLevel = game.level
        let oldPlayer = game.player

        #expect(!game.canPull)

        game.handle(.pull)

        #expect(game.level == oldLevel)
        #expect(game.player == oldPlayer)
    }
    
    
    @Test
    func undoRestoresMovementAndFacing() {
        let game = GameState()
        let originalPlayer = game.player

        game.handle(.move(.left))

        #expect(game.player.column == 1)
        #expect(game.canUndo)

        game.handle(.undo)

        #expect(game.player == originalPlayer)
        #expect(!game.canUndo)
    }

    @Test
    func undoRestoresBlockAndPlayer() {
        let game = GameState()

        game.handle(.move(.up))

        let previousPlayer = game.player
        let previousLevel = game.level

        game.handle(.pull)

        #expect(game.level != previousLevel)

        game.handle(.undo)

        #expect(game.level == previousLevel)
        #expect(game.player == previousPlayer)
    }

    @Test
    func undoRestoresPositionAfterFall() {
        let game = GameState()

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)

        let ledgePosition = game.player

        game.handle(.move(.right))

        #expect(game.player.elevation == 0)

        game.handle(.undo)

        #expect(game.player == ledgePosition)
        #expect(game.player.elevation == 1)
    }

    @Test
    func failedActionsDoNotCreateHistory() {
        let game = GameState()

        game.handle(.jump)
        game.handle(.pull)
        game.handle(.grab)

        #expect(game.historyCount == 0)
        #expect(!game.canUndo)
    }

    @Test
    func resetClearsHistory() {
        let game = GameState()
        let originalLevel = game.level
        let originalPlayer = game.player

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.historyCount == 2)

        game.handle(.reset)

        #expect(game.level == originalLevel)
        #expect(game.player == originalPlayer)
        #expect(game.historyCount == 0)
        #expect(!game.canUndo)
    }

    @Test
    func historyHasOneHundredActionLimit() {
        let game = GameState()

        for _ in 0..<60 {
            game.handle(.move(.left))
            game.handle(.move(.right))
        }

        #expect(game.historyCount == 100)

        for _ in 0..<100 {
            game.handle(.undo)
        }

        #expect(game.historyCount == 0)
        #expect(!game.canUndo)
    }

    
    @Test
    func connectedBlocksMoveTogether() {
        let game = GameState()

        game.handle(.move(.left))
        game.handle(.move(.up))

        #expect(game.targetGroupCount == 2)

        game.handle(.pull)

        #expect(game.level.cell(x: 0, y: 4)?.pullDepth == 1)
        #expect(game.level.cell(x: 1, y: 4)?.pullDepth == 1)
        #expect(game.player.depth == 2)
    }

    @Test
    func verticalGroupMovesTogether() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 3, groupID: 7)
        )
        game.level.setCell(
            x: 2, y: 3,
            cell: .block(colorIndex: 3, groupID: 7)
        )

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)
        #expect(game.level.cell(x: 2, y: 3)?.pullDepth == 1)
    }

    
    @Test
    func sameColorDifferentIDsMoveTogether() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 3, groupID: 7)
        )

        game.level.setCell(
            x: 3, y: 4,
            cell: .block(colorIndex: 3, groupID: 8)
        )

        game.handle(.move(.up))

        #expect(game.targetGroupCount == 2)

        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)
        #expect(game.level.cell(x: 3, y: 4)?.pullDepth == 1)
    }


    @Test
    func disconnectedCellsDoNotMoveTogether() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 3, groupID: 7)
        )
        game.level.setCell(
            x: 4, y: 4,
            cell: .block(colorIndex: 3, groupID: 7)
        )

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)
        #expect(game.level.cell(x: 4, y: 4)?.pullDepth == 0)
    }

    @Test
    func diagonalCellsAreNotConnected() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 3, groupID: 7)
        )
        game.level.setCell(
            x: 3, y: 3,
            cell: .block(colorIndex: 3, groupID: 7)
        )

        game.handle(.move(.up))
        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)
        #expect(game.level.cell(x: 3, y: 3)?.pullDepth == 0)
    }

    @Test
    func inconsistentGroupDepthIsRejected() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(
                colorIndex: 3,
                pullDepth: 0,
                groupID: 7
            )
        )
        game.level.setCell(
            x: 3, y: 4,
            cell: .block(
                colorIndex: 3,
                pullDepth: 1,
                groupID: 7
            )
        )

        game.handle(.move(.up))
        let oldLevel = game.level
        let oldPlayer = game.player

        #expect(!game.canPull)

        game.handle(.pull)

        #expect(game.level == oldLevel)
        #expect(game.player == oldPlayer)
    }

    @Test
    func sidePullMovesWholeGroup() {
        let game = GameState()

        game.level.setCell(
            x: 2, y: 4,
            cell: .block(
                colorIndex: 3,
                pullDepth: 1,
                groupID: 7
            )
        )
        game.level.setCell(
            x: 3, y: 4,
            cell: .block(
                colorIndex: 3,
                pullDepth: 1,
                groupID: 7
            )
        )

        game.player = PlayerState(
            column: 1,
            depth: 1,
            elevation: 0,
            facing: .right
        )

        #expect(game.canPull)

        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 2)
        #expect(game.level.cell(x: 3, y: 4)?.pullDepth == 2)
        #expect(game.player.depth == 2)
    }

    @Test
    func undoRestoresEntireGroup() {
        let game = GameState()

        game.handle(.move(.left))
        game.handle(.move(.up))

        let oldLevel = game.level
        let oldPlayer = game.player

        game.handle(.pull)
        game.handle(.undo)

        #expect(game.level == oldLevel)
        #expect(game.player == oldPlayer)
    }

    
    @Test
    func playableLevelStartsUnfinished() {
        let game = GameState.firstPlayableLevel()

        #expect(game.level.width == 5)
        #expect(game.level.height == 2)
        #expect(game.player.elevation == 0)
        #expect(game.goal?.elevation == 2)
        #expect(!game.isComplete)
    }

    @Test
    func reachingGoalCompletesLevel() {
        let game = GameState.firstPlayableLevel()

        let solution: [PlayerAction] = [
            .move(.up),
            .pull,
            .pull,
            .jump,
            .move(.up),
            .pull,
            .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        #expect(game.isComplete)
        #expect(game.player.elevation == 2)
        #expect(game.player.depth == 1)
        #expect(game.historyCount == 9)
    }

    @Test
    func completedLevelStopsMovement() {
        let game = GameState.firstPlayableLevel()

        let solution: [PlayerAction] = [
            .move(.up), .pull, .pull, .jump,
            .move(.up), .pull, .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        let finishedPlayer = game.player
        let finishedLevel = game.level
        let historyCount = game.historyCount

        game.handle(.move(.right))
        game.handle(.pull)

        #expect(game.player == finishedPlayer)
        #expect(game.level == finishedLevel)
        #expect(game.historyCount == historyCount)
    }

    @Test
    func undoReopensCompletedLevel() {
        let game = GameState.firstPlayableLevel()

        let solution: [PlayerAction] = [
            .move(.up), .pull, .pull, .jump,
            .move(.up), .pull, .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        #expect(game.isComplete)

        game.handle(.undo)

        #expect(!game.isComplete)
        #expect(game.player.elevation == 2)

        game.handle(.move(.down))

        #expect(game.isComplete)
    }

    @Test
    func resetRestoresPlayableLevel() {
        let game = GameState.firstPlayableLevel()

        let originalLevel = game.level
        let originalPlayer = game.player

        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.reset)

        #expect(game.level == originalLevel)
        #expect(game.player == originalPlayer)
        #expect(game.goal?.elevation == 2)
        #expect(!game.isComplete)
        #expect(!game.canUndo)
    }

    
    @Test
    func catalogContainsTrainingAndDevelopmentLevels() {
        #expect(LevelCatalog.levels.count == 23)
        #expect(LevelCatalog.nextID(after: 1) == 2)
        #expect(LevelCatalog.nextID(after: 2) == 3)
        #expect(LevelCatalog.nextID(after: 3) == 32)
        #expect(LevelCatalog.nextID(after: 36) == 37)
        #expect(LevelCatalog.nextID(after: 41) == 42)
        #expect(LevelCatalog.nextID(after: 46) == 47)
        #expect(LevelCatalog.nextID(after: 51) == nil)
    }

    @Test
    func secondLevelHasConnectedPlatform() {
        let game = LevelCatalog.makeGame(for: 2)

        game.handle(.move(.up))

        #expect(game.targetGroupCount == 2)

        game.handle(.pull)

        #expect(game.level.cell(x: 2, y: 1)?.pullDepth == 1)
        #expect(game.level.cell(x: 3, y: 1)?.pullDepth == 1)
    }

    @Test
    func secondLevelIsSolvable() {
        let game = LevelCatalog.makeGame(for: 2)

        let solution: [PlayerAction] = [
            .move(.up),
            .pull,
            .pull,
            .jump,
            .move(.up),
            .pull,
            .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        #expect(game.isComplete)
        #expect(game.player.elevation == 2)
        #expect(game.player.column == 2)
    }

    @Test
    func thirdLevelIsSolvable() {
        let game = LevelCatalog.makeGame(for: 3)

        let solution: [PlayerAction] = [
            .move(.up),
            .pull,
            .pull,
            .jump,
            .move(.right),
            .move(.up),
            .pull,
            .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        #expect(game.isComplete)
        #expect(game.player.column == 3)
        #expect(game.player.elevation == 2)
        #expect(game.historyCount == 10)
    }

    @Test
    func thirdLevelNeedsSidewaysMovement() {
        let game = LevelCatalog.makeGame(for: 3)

        // Try the first level's solution without moving right.
        let firstLevelSolution: [PlayerAction] = [
            .move(.up),
            .pull,
            .pull,
            .jump,
            .move(.up),
            .pull,
            .jump
        ]

        for action in firstLevelSolution {
            game.handle(action)
        }

        #expect(!game.isComplete)
        #expect(game.player.column == 2)
    }

    @Test
    func thirdLevelUndoRestoresGroup() {
        let game = LevelCatalog.makeGame(for: 3)

        game.handle(.move(.up))

        let originalLevel = game.level
        let originalPlayer = game.player

        game.handle(.pull)
        game.handle(.undo)

        #expect(game.level == originalLevel)
        #expect(game.player == originalPlayer)
    }

    @Test
    func switchingLevelsCreatesFreshGame() {
        let first = LevelCatalog.makeGame(for: 2)
        let second = LevelCatalog.makeGame(for: 2)

        first.handle(.move(.up))
        first.handle(.pull)

        #expect(first.level != second.level)
        #expect(second.historyCount == 0)
        #expect(!second.isComplete)

        let third = LevelCatalog.makeGame(for: 3)

        #expect(third.level != second.level)
        #expect(third.goal?.column == 3)
    }
    
    
    @Test
    func matchingColorsGroupWithoutAnID() {
        var board = Level(width: 3, height: 3)

        board.setCell(
            x: 0, y: 0,
            cell: .block(colorIndex: 4)
        )

        board.setCell(
            x: 1, y: 0,
            cell: .block(colorIndex: 4)
        )

        board.setCell(
            x: 1, y: 1,
            cell: .block(colorIndex: 4)
        )

        // This block only touches the others diagonally.
        board.setCell(
            x: 2, y: 2,
            cell: .block(colorIndex: 4)
        )

        #expect(board.connectedGroup(atX: 0, y: 0).count == 3)
        #expect(board.connectedGroup(atX: 2, y: 2).count == 1)
    }

    @Test
    func grayBlocksMoveTogetherInTraining02() {
        let game = LevelCatalog.makeGame(for: 2)

        game.handle(.move(.left))
        game.handle(.move(.up))

        // Four gray blocks are connected on the left.
        #expect(game.targetGroupCount == 4)
        #expect(game.canPull)

        game.handle(.pull)

        #expect(game.level.cell(x: 0, y: 0)?.pullDepth == 1)
        #expect(game.level.cell(x: 1, y: 0)?.pullDepth == 1)
        #expect(game.level.cell(x: 0, y: 1)?.pullDepth == 1)
        #expect(game.level.cell(x: 1, y: 1)?.pullDepth == 1)

        // Disconnected gray blocks on the right stay put.
        #expect(game.level.cell(x: 4, y: 1)?.pullDepth == 0)
    }

    
    @Test
    func touchingCellsFormOneVisualRegion() {
        var board = Level(width: 3, height: 2)

        board.setCell(
            x: 0, y: 0,
            cell: .block(colorIndex: 4)
        )
        board.setCell(
            x: 1, y: 0,
            cell: .block(colorIndex: 4)
        )
        board.setCell(
            x: 0, y: 1,
            cell: .block(colorIndex: 4)
        )

        let regions = board.visualRegions()

        #expect(regions.count == 1)
        #expect(regions[0].cells.count == 3)
        #expect(regions[0].perimeterEdgeCount == 8)
    }

    @Test
    func differentColorsHaveSeparateVisualRegions() {
        var board = Level(width: 2, height: 1)

        board.setCell(
            x: 0, y: 0,
            cell: .block(colorIndex: 1)
        )
        board.setCell(
            x: 1, y: 0,
            cell: .block(colorIndex: 2)
        )

        #expect(board.visualRegions().count == 2)
    }

    @Test
    func differentDepthsHaveSeparateVisualRegions() {
        var board = Level(width: 2, height: 1)

        board.setCell(
            x: 0, y: 0,
            cell: .block(colorIndex: 2, pullDepth: 0)
        )
        board.setCell(
            x: 1, y: 0,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )

        #expect(board.connectedGroup(atX: 0, y: 0).count == 2)
        #expect(board.visualRegions().count == 2)
    }

    @Test
    func training02HasTwoGrayVisualRegions() {
        let game = LevelCatalog.makeGame(for: 2)

        let grayRegions = game.level.visualRegions().filter {
            $0.colorIndex == 0
        }

        #expect(grayRegions.count == 2)
        #expect(grayRegions.map(\.cells.count).sorted() == [3, 4])
        // A 2x2 square and a 3-cell L both have 8 outside edges.
    #expect(grayRegions.map(\.perimeterEdgeCount).sorted() == [8, 8])
    }

    @Test
    func undoRestoresOriginalVisualRegions() {
        let game = LevelCatalog.makeGame(for: 2)

        let before = game.level.visualRegions().map {
            ($0.colorIndex, $0.pullDepth, $0.cells.count)
        }

        game.handle(.move(.left))
        game.handle(.move(.up))
        game.handle(.pull)

        let pulledGray = game.level.visualRegions().first {
            $0.colorIndex == 0 && $0.cells.count == 4
        }

        #expect(pulledGray?.pullDepth == 1)

        game.handle(.undo)

        let after = game.level.visualRegions().map {
            ($0.colorIndex, $0.pullDepth, $0.cells.count)
        }

        #expect(before.count == after.count)

        for index in before.indices {
            #expect(before[index].0 == after[index].0)
            #expect(before[index].1 == after[index].1)
            #expect(before[index].2 == after[index].2)
        }
    }
    
    
    @Test
    func progressStartsEmpty() {
        let name = "PushNMove.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer {
            defaults.removePersistentDomain(forName: name)
        }

        let progress = LevelProgress(defaults: defaults)

        #expect(progress.completedCount == 0)
        #expect(!progress.isComplete(1))
    }

    @Test
    func completionIsSaved() {
        let name = "PushNMove.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer {
            defaults.removePersistentDomain(forName: name)
        }

        let progress = LevelProgress(defaults: defaults)
        progress.markComplete(2)

        let reopened = LevelProgress(defaults: defaults)

        #expect(reopened.completedCount == 1)
        #expect(reopened.isComplete(2))
    }

    @Test
    func repeatedCompletionCountsOnce() {
        let name = "PushNMove.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer {
            defaults.removePersistentDomain(forName: name)
        }

        let progress = LevelProgress(defaults: defaults)

        progress.markComplete(1)
        progress.markComplete(1)
        progress.markComplete(1)

        #expect(progress.completedCount == 1)
    }

    @Test
    func unknownLevelsAreNotSaved() {
        let name = "PushNMove.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer {
            defaults.removePersistentDomain(forName: name)
        }

        let progress = LevelProgress(defaults: defaults)

        progress.markComplete(99)

        #expect(progress.completedCount == 0)
        #expect(!progress.isComplete(99))
    }

    @Test
    func resettingGamePreservesCompletionRecord() {
        let name = "PushNMove.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer {
            defaults.removePersistentDomain(forName: name)
        }

        let progress = LevelProgress(defaults: defaults)
        let game = LevelCatalog.makeGame(for: 1)

        progress.markComplete(1)

        game.handle(.move(.up))
        game.handle(.reset)

        #expect(progress.isComplete(1))
        #expect(game.historyCount == 0)
        #expect(!game.isComplete)
    }



    @Test
    func moveCounterStartsAtZero() {
        let game = GameState.firstPlayableLevel()
        #expect(game.moveCount == 0)
    }

    @Test
    func moveCounterTracksCompletedSolution() {
        let game = GameState.firstPlayableLevel()
        let solution: [PlayerAction] = [
            .move(.up), .pull, .pull, .jump,
            .move(.up), .pull, .jump,
            .move(.up), .move(.down)
        ]

        for action in solution {
            game.handle(action)
        }

        #expect(game.isComplete)
        #expect(game.moveCount == 9)
    }

    @Test
    func blockedMovesDoNotIncreaseScore() {
        let game = GameState.firstPlayableLevel()
        game.handle(.jump)
        #expect(game.moveCount == 0)
        game.handle(.move(.up))
        game.handle(.move(.up))
        #expect(game.moveCount == 1)
    }

    @Test
    func turningInPlaceDoesNotIncreaseScore() {
        let game = GameState.firstPlayableLevel()
        game.handle(.move(.up))
        game.handle(.move(.left))
        game.handle(.move(.up))
        #expect(game.player.facing == .up)
        #expect(game.moveCount == 2)
    }

    @Test
    func undoRestoresMoveCounter() {
        let game = GameState.firstPlayableLevel()
        game.handle(.move(.up))
        game.handle(.pull)
        #expect(game.moveCount == 2)
        game.handle(.undo)
        #expect(game.moveCount == 1)
        game.handle(.undo)
        #expect(game.moveCount == 0)
    }

    @Test
    func resetClearsMoveCounter() {
        let game = GameState.firstPlayableLevel()
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.reset)
        #expect(game.moveCount == 0)
        #expect(!game.canUndo)
    }

    @Test
    func bestScorePersistsAndOnlyImproves() {
        let name = "PushNMove.BestScoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let progress = LevelProgress(defaults: defaults)

        progress.recordCompletion(levelID: 1, moves: 9)
        progress.recordCompletion(levelID: 1, moves: 12)
        #expect(progress.bestMoves(for: 1) == 9)

        progress.recordCompletion(levelID: 1, moves: 7)
        let reloaded = LevelProgress(defaults: defaults)
        #expect(reloaded.isComplete(1))
        #expect(reloaded.bestMoves(for: 1) == 7)
    }

    @Test
    func oldClearRecordsRemainWithoutBestScores() {
        let name = "PushNMove.LegacyProgressTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let original = LevelProgress(defaults: defaults)
        original.markComplete(2)
        let reloaded = LevelProgress(defaults: defaults)
        #expect(reloaded.isComplete(2))
        #expect(reloaded.bestMoves(for: 2) == nil)
    }

    @Test
    func invalidLevelsCannotStoreScores() {
        let name = "PushNMove.InvalidScoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let progress = LevelProgress(defaults: defaults)
        progress.recordCompletion(levelID: 99, moves: 3)
        #expect(progress.completedCount == 0)
        #expect(progress.bestMoves(for: 99) == nil)
    }

    @Test
    func replayKeepsSeparateBestScoresPerLevel() {
        let name = "PushNMove.MultiScoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let progress = LevelProgress(defaults: defaults)
        progress.recordCompletion(levelID: 1, moves: 7)
        progress.recordCompletion(levelID: 2, moves: 11)
        progress.recordCompletion(levelID: 1, moves: 10)
        progress.recordCompletion(levelID: 3, moves: 0)

        #expect(progress.completedCount == 3)
        #expect(progress.bestMoves(for: 1) == 7)
        #expect(progress.bestMoves(for: 2) == 11)
        #expect(progress.bestMoves(for: 3) == nil)
    }


    @Test
    func editorStartsWithTrainingBoard() {
        let draft = LevelEditorDraft()
        let training = GameState.firstPlayableLevel()

        #expect(draft.level == training.level)
        #expect(draft.goalColumn == 2)
        #expect(draft.canPlaytest)
    }

    @Test
    func paintingChangesColorsWithoutChangingTrainingLevel() {
        var draft = LevelEditorDraft()
        let trainingBefore = GameState.firstPlayableLevel().level

        draft.apply(.gray, x: 2, y: 1)
        draft.apply(.blue, x: 3, y: 1)

        #expect(draft.level.cell(x: 2, y: 1)?.colorIndex == 0)
        #expect(draft.level.cell(x: 3, y: 1)?.colorIndex == 2)
        #expect(GameState.firstPlayableLevel().level == trainingBefore)
    }

    @Test
    func editorSameColorNeighborsUseNormalGrouping() {
        var draft = LevelEditorDraft()

        draft.apply(.red, x: 0, y: 1)
        draft.apply(.red, x: 1, y: 1)

        let group = draft.level.connectedGroup(atX: 0, y: 1)
        #expect(group.contains(GridCellPosition(x: 0, y: 1)))
        #expect(group.contains(GridCellPosition(x: 1, y: 1)))
    }

    @Test
    func eraserCannotRemoveGoalSupport() {
        var draft = LevelEditorDraft()

        draft.apply(.erase, x: 0, y: 0)
        #expect(draft.level.cell(x: 0, y: 0)?.isOccupied == false)

        draft.apply(.erase, x: 2, y: 0)
        #expect(draft.level.cell(x: 2, y: 0)?.isOccupied == true)
    }

    @Test
    func goalToolMovesGoalAndRestoresRequiredBlock() {
        var draft = LevelEditorDraft()

        draft.apply(.erase, x: 4, y: 0)
        draft.apply(.goal, x: 4, y: 0)

        #expect(draft.goalColumn == 4)
        #expect(draft.level.cell(x: 4, y: 0)?.isOccupied == true)
        #expect(draft.canPlaytest)
    }

    @Test
    func editorPlaytestUsesPaintedBoardAndGoal() {
        var draft = LevelEditorDraft()

        draft.apply(.gray, x: 0, y: 1)
        draft.apply(.goal, x: 3, y: 0)

        let game = draft.makeGame()

        #expect(game.level == draft.level)
        #expect(game.goal?.column == 3)
        #expect(game.player.column == 2)
        #expect(game.player.depth == 2)
        #expect(!game.isComplete)
    }

    @Test
    func emptyLowerRowCannotBePlaytested() {
        var draft = LevelEditorDraft()

        for x in 0..<5 {
            draft.apply(.erase, x: x, y: 1)
        }

        #expect(!draft.canPlaytest)
    }

    @Test
    func invalidEditorTapsDoNotChangeTheBoard() {
        var draft = LevelEditorDraft()
        let old = draft

        draft.apply(.blue, x: -1, y: 0)
        draft.apply(.erase, x: 9, y: 1)
        draft.apply(.goal, x: 4, y: 1)

        #expect(draft == old)
    }


    @Test
    func customLibraryStartsEmpty() {
        let name = "PushNMove.CustomEmpty.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let library = CustomLevelLibrary(defaults: defaults)
        #expect(library.savedLevels.isEmpty)
    }

    @Test
    func savingDraftPreservesPaintedBlocksAndGoal() {
        let name = "PushNMove.CustomDraft.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        var draft = LevelEditorDraft()
        draft.apply(.gray, x: 0, y: 1)
        draft.apply(.goal, x: 3, y: 0)

        let library = CustomLevelLibrary(defaults: defaults)
        let saved = library.save(named: "Side Climb", draft: draft)

        #expect(saved != nil)
        #expect(saved?.name == "Side Climb")
        #expect(saved?.goalColumn == 3)
        #expect(saved?.level == draft.level)
        #expect(saved?.makeGame().goal?.column == 3)
    }

    @Test
    func customLevelPersistsAfterLibraryReopens() {
        let name = "PushNMove.CustomReopen.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let library = CustomLevelLibrary(defaults: defaults)
        let saved = library.save(named: "My Puzzle", draft: LevelEditorDraft())

        let reopened = CustomLevelLibrary(defaults: defaults)
        #expect(reopened.savedLevels.count == 1)
        #expect(reopened.savedLevels.first?.id == saved?.id)
        #expect(reopened.savedLevels.first?.name == "My Puzzle")
        #expect(reopened.savedLevels.first?.makeDraft().canPlaytest == true)
    }

    @Test
    func deletingCustomLevelPersists() {
        let name = "PushNMove.CustomDelete.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let library = CustomLevelLibrary(defaults: defaults)
        let saved = library.save(named: "Delete Me", draft: LevelEditorDraft())
        #expect(library.savedLevels.count == 1)

        if let id = saved?.id {
            library.remove(id: id)
        }

        #expect(library.savedLevels.isEmpty)
        #expect(CustomLevelLibrary(defaults: defaults).savedLevels.isEmpty)
    }

    @Test
    func customLibraryRejectsDraftWithoutLowerBlocks() {
        let name = "PushNMove.CustomInvalid.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        var draft = LevelEditorDraft()
        for x in 0..<5 {
            draft.apply(.erase, x: x, y: 1)
        }

        let library = CustomLevelLibrary(defaults: defaults)
        #expect(library.save(named: "Unplayable", draft: draft) == nil)
        #expect(library.savedLevels.isEmpty)
    }

    @Test
    func customLevelNameMustBeValid() {
        let name = "PushNMove.CustomName.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let library = CustomLevelLibrary(defaults: defaults)
        let draft = LevelEditorDraft()

        #expect(library.save(named: "   ", draft: draft) == nil)
        #expect(library.save(
            named: String(repeating: "A", count: 61),
            draft: draft
        ) == nil)

        let saved = library.save(named: "  Climbing  ", draft: draft)
        #expect(saved?.name == "Climbing")
        #expect(library.savedLevels.count == 1)
    }

    @Test
    func corruptedSavedLevelsAreIgnored() {
        let name = "PushNMove.CustomCorrupt.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(
            Data("not valid JSON".utf8),
            forKey: "PushNMove.customLevels.v1"
        )

        let library = CustomLevelLibrary(defaults: defaults)
        #expect(library.savedLevels.isEmpty)
    }

    @Test
    func savingCustomLevelsDoesNotAffectTrainingProgress() {
        let name = "PushNMove.CustomSeparate.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let progress = LevelProgress(defaults: defaults)
        progress.recordCompletion(levelID: 1, moves: 7)

        let library = CustomLevelLibrary(defaults: defaults)
        library.save(named: "Test Wall", draft: LevelEditorDraft())
        let customGame = library.savedLevels[0].makeGame()

        #expect(!customGame.isComplete)
        #expect(customGame.goal?.elevation == 2)

        let reopened = LevelProgress(defaults: defaults)
        #expect(reopened.isComplete(1))
        #expect(reopened.bestMoves(for: 1) == 7)
        #expect(reopened.completedCount == 1)
    }


    @Test
    func editorFloodFillRecolorsOnlyConnectedOldColor() {
        var draft = LevelEditorDraft()
        draft.apply(.red, x: 0, y: 0)
        draft.apply(.red, x: 1, y: 0)
        draft.apply(.red, x: 2, y: 0)

        draft.fill(colorIndex: 4, x: 0, y: 0)

        #expect(draft.level.cell(x: 0, y: 0)?.colorIndex == 4)
        #expect(draft.level.cell(x: 1, y: 0)?.colorIndex == 4)
        #expect(draft.level.cell(x: 2, y: 0)?.colorIndex == 4)
        #expect(draft.level.cell(x: 3, y: 0)?.colorIndex == 4)
        #expect(draft.level.cell(x: 0, y: 1)?.colorIndex == 2)
    }

    @Test
    func editorFloodFillDoesNotCrossOtherColors() {
        var draft = LevelEditorDraft()
        draft.apply(.red, x: 0, y: 1)
        draft.apply(.red, x: 1, y: 1)
        draft.apply(.blue, x: 2, y: 1)

        draft.fill(colorIndex: 3, x: 0, y: 1)

        #expect(draft.level.cell(x: 0, y: 1)?.colorIndex == 3)
        #expect(draft.level.cell(x: 1, y: 1)?.colorIndex == 3)
        #expect(draft.level.cell(x: 2, y: 1)?.colorIndex == 2)
    }

    @Test
    func editorFloodFillCanPaintEmptyCells() {
        var draft = LevelEditorDraft()
        draft.apply(.erase, x: 0, y: 0)
        draft.apply(.erase, x: 1, y: 0)

        draft.fill(colorIndex: 2, x: 0, y: 0)

        #expect(draft.level.cell(x: 0, y: 0)?.isOccupied == true)
        #expect(draft.level.cell(x: 1, y: 0)?.isOccupied == true)
        #expect(draft.level.cell(x: 0, y: 0)?.colorIndex == 2)
        #expect(draft.level.cell(x: 1, y: 0)?.colorIndex == 2)
    }

    @Test
    func editorEyedropperSamplesColorsAndErasedCells() {
        var draft = LevelEditorDraft()
        draft.apply(.gray, x: 0, y: 0)
        draft.apply(.erase, x: 1, y: 0)

        #expect(draft.sampleBrush(x: 0, y: 0) == .gray)
        #expect(draft.sampleBrush(x: 1, y: 0) == .erase)
        #expect(draft.sampleBrush(x: -1, y: 0) == nil)
        #expect(draft.sampleBrush(x: 3, y: 0) == .yellow)
    }

    @Test
    func editorOneStrokeCreatesOneUndoStep() {
        var draft = LevelEditorDraft()
        let original = draft
        var history = EditorChangeHistory()

        history.beginStroke(current: draft)
        draft.apply(.red, x: 0, y: 1)
        draft.apply(.red, x: 1, y: 1)
        draft.apply(.red, x: 2, y: 1)
        history.endStroke(current: draft)

        #expect(history.undoCount == 1)
        #expect(history.canUndo)

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        #expect(draft == original)
        #expect(history.canRedo)
    }

    @Test
    func editorRedoRestoresEntireStroke() {
        var draft = LevelEditorDraft()
        var history = EditorChangeHistory()

        history.beginStroke(current: draft)
        draft.fill(colorIndex: 1, x: 1, y: 0)
        history.endStroke(current: draft)
        let painted = draft

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        if let next = history.redo(current: draft) {
            draft = next
        }

        #expect(draft == painted)
        #expect(history.canUndo)
        #expect(!history.canRedo)
    }

    @Test
    func editorNewStrokeClearsRedoHistory() {
        var draft = LevelEditorDraft()
        var history = EditorChangeHistory()

        history.beginStroke(current: draft)
        draft.apply(.green, x: 0, y: 0)
        history.endStroke(current: draft)

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        #expect(history.canRedo)

        history.beginStroke(current: draft)
        draft.apply(.blue, x: 0, y: 0)
        history.endStroke(current: draft)

        #expect(!history.canRedo)
        #expect(history.canUndo)
    }

    @Test
    func editorNoChangeDoesNotCreateUndoHistory() {
        let draft = LevelEditorDraft()
        var history = EditorChangeHistory()

        history.beginStroke(current: draft)
        history.endStroke(current: draft)

        #expect(history.undoCount == 0)
        #expect(!history.canUndo)
    }

    @Test
    func editorUndoRestoresGoalAndEraseTogether() {
        var draft = LevelEditorDraft()
        var history = EditorChangeHistory()
        let original = draft

        history.beginStroke(current: draft)
        draft.apply(.erase, x: 4, y: 0)
        draft.apply(.goal, x: 4, y: 0)
        history.endStroke(current: draft)

        #expect(draft.goalColumn == 4)

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        #expect(draft == original)
        #expect(draft.goalColumn == 2)
    }

    @Test
    func editorLoadingDraftCanClearUndoAndRedo() {
        var history = EditorChangeHistory()
        var draft = LevelEditorDraft()

        history.beginStroke(current: draft)
        draft.apply(.green, x: 0, y: 0)
        history.endStroke(current: draft)

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        history.clear()

        #expect(!history.canUndo)
        #expect(!history.canRedo)
        #expect(history.undoCount == 0)
    }

    @Test
    func editorHistoryStopsAtFiftyStrokes() {
        var draft = LevelEditorDraft()
        var history = EditorChangeHistory()

        for index in 0..<60 {
            history.beginStroke(current: draft)
            draft.apply(index.isMultiple(of: 2) ? .red : .blue, x: 0, y: 1)
            history.endStroke(current: draft)
        }

        #expect(history.undoCount == 50)
    }

    @Test
    func editorToolChoicesKeepColorAndDragRules() {
        #expect(EditorBrush.blue.colorIndex == 2)
        #expect(EditorBrush.gray.colorIndex == 0)
        #expect(EditorBrush.bucket.colorIndex == nil)
        #expect(EditorBrush.eyedropper.colorIndex == nil)
        #expect(EditorBrush.red.supportsDragging)
        #expect(EditorBrush.erase.supportsDragging)
        #expect(!EditorBrush.bucket.supportsDragging)
        #expect(!EditorBrush.goal.supportsDragging)
    }


    @Test
    func resizeKeepsExistingBlocksAtBottom() {
        var draft = LevelEditorDraft()
        let originalBottom = (0..<5).map {
            draft.level.cell(x: $0, y: 1)
        }

        let resizeResult1 = draft.resize(width: 7, height: 4)

        #expect(resizeResult1)
        #expect(draft.level.width == 7)
        #expect(draft.level.height == 4)

        for x in 0..<5 {
            #expect(draft.level.cell(x: x, y: 3) == originalBottom[x])
        }

        #expect(draft.goalColumn == 2)
        #expect(draft.level.cell(x: 2, y: 0)?.isOccupied == true)
        #expect(draft.canPlaytest)
    }

    @Test
    func resizeClampsGoalAfterShrinkingWidth() {
        var draft = LevelEditorDraft()
        draft.apply(.goal, x: 4, y: 0)

        let resizeResult2 = draft.resize(width: 3, height: 2)

        #expect(resizeResult2)
        #expect(draft.goalColumn == 2)
        #expect(draft.canPlaytest)
    }

    @Test
    func editorRejectsSizesBeyondAllowedRange() {
        var draft = LevelEditorDraft()
        let original = draft

        let resizeResult3 = draft.resize(width: 17, height: 2)

        #expect(!resizeResult3)
        let resizeResult4 = draft.resize(width: 2, height: 2)
        #expect(!resizeResult4)
        let resizeResult5 = draft.resize(width: 5, height: 1)
        #expect(!resizeResult5)
        let resizeResult6 = draft.resize(width: 5, height: 17)
        #expect(!resizeResult6)
        #expect(draft == original)
    }

    @Test
    func largeCustomGameUsesCenteredStartPosition() {
        var draft = LevelEditorDraft()
        let resizeResult7 = draft.resize(width: 15, height: 9)
        #expect(resizeResult7)
        let game = draft.makeGame()

        #expect(game.level.width == 15)
        #expect(game.level.height == 9)
        #expect(game.player.column == 7)
        #expect(game.goal?.elevation == 9)
    }

    @Test
    func largeSavedLevelReopensWithCorrectSize() {
        let name = "PushNMove.Resizable.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        var draft = LevelEditorDraft()
        let resizeResult8 = draft.resize(width: 16, height: 16)
        #expect(resizeResult8)
        draft.apply(.blue, x: 15, y: 15)

        let library = CustomLevelLibrary(defaults: defaults)
        #expect(library.save(named: "Big Wall", draft: draft) != nil)

        let reopened = CustomLevelLibrary(defaults: defaults)
        #expect(reopened.savedLevels.count == 1)
        #expect(reopened.savedLevels.first?.level.width == 16)
        #expect(reopened.savedLevels.first?.level.height == 16)
        #expect(reopened.savedLevels.first?.level.cell(x: 15, y: 15)?.colorIndex == 2)
    }

    @Test
    func qrCodeRoundTripPreservesSmallPuzzle() throws {
        var draft = LevelEditorDraft()
        draft.apply(.gray, x: 0, y: 1)
        draft.apply(.erase, x: 4, y: 1)
        draft.apply(.goal, x: 3, y: 0)

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "My First QR",
            level: draft.level,
            goalColumn: draft.goalColumn,
            savedAt: Date()
        )

        let code = try LevelShareCodec.encode(saved)
        #expect(code.hasPrefix(LevelShareCodec.prefix))

        let decoded = try LevelShareCodec.decode(code)
        #expect(decoded.name == saved.name)
        #expect(decoded.level == saved.level)
        #expect(decoded.goalColumn == saved.goalColumn)
        #expect(decoded.id != saved.id)
        #expect(decoded.isValid)
    }

    @Test
    func qrCodeRoundTripPreservesMaximumGrid() throws {
        var draft = LevelEditorDraft()
        let resizeResult9 = draft.resize(width: 16, height: 16)
        #expect(resizeResult9)

        for y in 0..<16 {
            for x in 0..<16 {
                let brushes: [EditorBrush] = [
                    .gray, .red, .blue, .green, .yellow
                ]
                draft.apply(brushes[(x + y) % brushes.count], x: x, y: y)
            }
        }
        draft.apply(.erase, x: 1, y: 0)

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "16 by 16",
            level: draft.level,
            goalColumn: draft.goalColumn,
            savedAt: Date()
        )

        let code = try LevelShareCodec.encode(saved)
        let decoded = try LevelShareCodec.decode(code)

        #expect(decoded.level.width == 16)
        #expect(decoded.level.height == 16)
        #expect(decoded.level == saved.level)
    }

    @Test
    func qrCodeRejectsOtherApplicationsAndBadText() {
        #expect(throws: LevelShareError.invalidCode) {
            _ = try LevelShareCodec.decode("https://example.com")
        }
        #expect(throws: LevelShareError.invalidCode) {
            _ = try LevelShareCodec.decode("PNM1:not-valid-base64!")
        }
    }

    @Test
    func qrCodeRejectsAlteredChecksum() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Checksum",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )

        let code = try LevelShareCodec.encode(saved)
        let encoded = String(code.dropFirst(LevelShareCodec.prefix.count))
        var base64 = encoded.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        while base64.count % 4 != 0 { base64.append("=") }

        var data = Array(Data(base64Encoded: base64)!)
        data[6] ^= 1

        let badEncoded = Data(data).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        #expect(throws: LevelShareError.corruptedCode) {
            _ = try LevelShareCodec.decode(LevelShareCodec.prefix + badEncoded)
        }
    }

    @Test
    func qrCodeRejectsUnsupportedVersion() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Version",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )

        let code = try LevelShareCodec.encode(saved)
        var encoded = String(code.dropFirst(LevelShareCodec.prefix.count))
        encoded.replaceSubrange(encoded.startIndex...encoded.startIndex, with: "C")

        #expect(throws: LevelShareError.unsupportedVersion) {
            _ = try LevelShareCodec.decode(LevelShareCodec.prefix + encoded)
        }
    }

    @Test
    func importedQRIsSavedAsIndependentLocalLevel() throws {
        let name = "PushNMove.QRImport.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let original = SavedCustomLevel(
            id: UUID(),
            name: "Friend's Puzzle",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )

        let decoded = try LevelShareCodec.decode(
            LevelShareCodec.encode(original)
        )

        let library = CustomLevelLibrary(defaults: defaults)
        let imported = library.importShared(decoded)
        #expect(imported != nil)
        #expect(imported?.id != original.id)
        #expect(imported?.level == original.level)

        let reloaded = CustomLevelLibrary(defaults: defaults)
        #expect(reloaded.savedLevels.count == 1)
        #expect(reloaded.savedLevels.first?.name == "Friend's Puzzle")
    }

    @Test
    func qrExportRejectsPulledBlocks() {
        var level = LevelEditorDraft().level
        level.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Invalid",
            level: level,
            goalColumn: 2,
            savedAt: Date()
        )

        #expect(throws: LevelShareError.invalidLevel) {
            _ = try LevelShareCodec.encode(saved)
        }
    }

    @Test
    func resizingCanBeUndoneInOneStep() {
        var draft = LevelEditorDraft()
        var history = EditorChangeHistory()
        let original = draft

        history.beginStroke(current: draft)
        let resizeResult10 = draft.resize(width: 9, height: 6)
        #expect(resizeResult10)
        history.endStroke(current: draft)

        #expect(history.undoCount == 1)

        if let previous = history.undo(current: draft) {
            draft = previous
        }

        #expect(draft == original)
    }

    @Test
    func qrImportDoesNotOverwriteTrainingProgress() throws {
        let name = "PushNMove.QRProgress.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        let progress = LevelProgress(defaults: defaults)
        progress.recordCompletion(levelID: 1, moves: 7)

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Imported",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )
        let decoded = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        let library = CustomLevelLibrary(defaults: defaults)
        library.importShared(decoded)

        let reopened = LevelProgress(defaults: defaults)
        #expect(reopened.isComplete(1))
        #expect(reopened.bestMoves(for: 1) == 7)
    }


    @Test
    func deepLinkQRRoundTripPreservesLevel() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Camera QR Test",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )

        let code = try LevelShareCodec.encode(saved)
        let link = LevelDeepLink.makeURL(for: code)

        #expect(link?.scheme == "pushnmove")
        #expect(link?.host == "import")
        #expect(link != nil)

        guard let link,
              let extractedCode = LevelDeepLink.code(from: link.absoluteString)
        else { return }

        #expect(extractedCode == code)
        let decoded = try LevelShareCodec.decode(extractedCode)
        #expect(decoded.level == saved.level)
        #expect(decoded.name == saved.name)
    }

    @Test
    func legacyQRPayloadStillWorksWithoutDeepLink() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Old QR",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )

        let legacyCode = try LevelShareCodec.encode(saved)
        let importedCode = LevelDeepLink.code(from: legacyCode)

        #expect(importedCode == legacyCode)
        let decoded = try LevelShareCodec.decode(legacyCode)
        #expect(decoded.name == "Old QR")
    }

    @Test
    func deepLinkRejectsOtherSchemesAndRoutes() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Reject Link",
            level: LevelEditorDraft().level,
            goalColumn: 2,
            savedAt: Date()
        )
        let code = try LevelShareCodec.encode(saved)
        let encoded = code.addingPercentEncoding(
            withAllowedCharacters: .urlQueryAllowed
        ) ?? code

        #expect(LevelDeepLink.code(from: "https://example.com/?code=\(encoded)") == nil)
        #expect(LevelDeepLink.code(from: "pushnmove://wrong?code=\(encoded)") == nil)
        #expect(LevelDeepLink.code(from: "pushnmove://import/other?code=\(encoded)") == nil)
        #expect(LevelDeepLink.code(from: "pushnmove://import?code=\(encoded)&extra=1") == nil)
    }

    @Test
    func deepLinkRejectsInvalidLevelPayload() {
        #expect(LevelDeepLink.makeURL(for: "PNM1:broken") == nil)
        #expect(LevelDeepLink.code(from: "not a qr code") == nil)
        #expect(LevelDeepLink.code(from: "https://openai.com") == nil)
    }

    @Test
    func deepLinkSharesQRWithoutAccounts() throws {
        var draft = LevelEditorDraft()
        let didResize = draft.resize(width: 12, height: 8)
        #expect(didResize)

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Offline QR Level",
            level: draft.level,
            goalColumn: draft.goalColumn,
            savedAt: Date()
        )

        let compactCode = try LevelShareCodec.encode(saved)
        guard let url = LevelDeepLink.makeURL(for: compactCode),
              let code = LevelDeepLink.code(from: url.absoluteString)
        else {
            Issue.record("Cannot produce shareable link")
            return
        }

        let imported = try LevelShareCodec.decode(code)
        #expect(imported.level.width == 12)
        #expect(imported.level.height == 8)
        #expect(imported.level == saved.level)
        #expect(imported.isValid)
    }


    // MARK: - Checkpoint 21: grab interaction and movement feedback

    @Test
    func grabbingThenMovingPullsAndPushesWithoutTurning() {
        let game = GameState()
        game.handle(.move(.up))
        let beforeGrabHistory = game.historyCount

        game.handle(.grab)
        #expect(game.isGrabbing)
        #expect(game.historyCount == beforeGrabHistory + 1)

        game.handle(.move(.down))
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 1)
        #expect(game.player.depth == 2)
        #expect(game.player.facing == .up)
        #expect(game.isGrabbing)

        game.handle(.move(.up))
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
        #expect(game.player.depth == 1)

        game.handle(.releaseGrab)
        #expect(!game.isGrabbing)
    }

    @Test
    func grabbingOutOfReachDoesNotMoveOrRecordHistory() {
        let game = GameState()
        let player = game.player

        game.handle(.grab)

        #expect(!game.isGrabbing)
        #expect(game.player == player)
        #expect(game.historyCount == 0)
        #expect(game.statusText.contains("Move into reach"))
    }

    @Test
    func grabbingPreventsUnintendedJumpOrSidewaysMotion() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.grab)
        let player = game.player

        game.handle(.jump)
        #expect(game.player == player)
        #expect(game.statusText.contains("Release the block"))

        game.handle(.move(.right))
        #expect(game.player == player)
        #expect(game.isGrabbing)
        #expect(game.statusText.contains("Release the block"))
    }

    @Test
    func grabbedBlockReportsBothDepthLimits() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.grab)

        game.handle(.move(.up))
        #expect(game.statusText.contains("fully pushed in"))
        #expect(game.isGrabbing)

        for _ in 0..<3 {
            game.handle(.move(.down))
        }

        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 3)

        game.handle(.move(.down))
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 3)
        #expect(game.statusText.contains("fully pulled out"))
    }

    @Test
    func sidePullExplainsWhenFootingWouldBeLost() {
        // Isolate the target so adjacent prototype colors cannot create
        // a separate group-depth failure before the footing check.
        var board = Level(width: 5, height: 5)
        board.setCell(
            x: 1, y: 4,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )
        board.setCell(
            x: 2, y: 3,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )
        let startingPlayer = PlayerState(
            column: 1, depth: 1, elevation: 1, facing: .right
        )
        let game = GameState(level: board, start: startingPlayer)
        #expect(game.targetGroupCount == 1)

        game.handle(.grab)
        #expect(game.isGrabbing)

        game.handle(.move(.down))
        #expect(game.statusText.contains("lose your footing"))
        #expect(game.player == startingPlayer)
        #expect(game.level == board)
    }

    @Test
    func sidePushExplainsPlayerClearanceObstruction() {
        let game = GameState()
        game.level.setCell(
            x: 1, y: 4,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )
        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )
        game.player = PlayerState(
            column: 1, depth: 2, elevation: 0, facing: .right
        )
        game.handle(.grab)
        #expect(game.isGrabbing)

        game.handle(.move(.up))
        #expect(game.statusText.contains("Another block is in your way"))
        #expect(game.player.depth == 2)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 2)
    }

    @Test
    func playerCannotMoveTheirOwnSupportingGroup() {
        var board = Level(width: 4, height: 2)
        board.setCell(
            x: 1, y: 1,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )
        board.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )

        let player = PlayerState(
            column: 1, depth: 1, elevation: 1, facing: .right
        )
        let game = GameState(level: board, start: player)
        game.handle(.grab)
        #expect(game.isGrabbing)

        game.handle(.move(.down))
        #expect(game.level == board)
        #expect(game.player == player)
        #expect(game.statusText.contains("standing on"))
    }

    @Test
    func sideGripReleasesWhenPushingFaceFlush() {
        let game = GameState()
        game.level.setCell(x: 1, y: 4, cell: .empty)
        game.level.setCell(
            x: 2, y: 4,
            cell: .block(colorIndex: 2, pullDepth: 1)
        )
        game.player = PlayerState(
            column: 1, depth: 1, elevation: 0, facing: .right
        )
        game.handle(.grab)
        #expect(game.isGrabbing)

        game.handle(.move(.up))
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
        #expect(game.player.depth == 0)
        #expect(!game.isGrabbing)
        #expect(game.statusText.contains("Grip released"))
    }

    @Test
    func resetReleasesHeldBlock() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.grab)
        #expect(game.isGrabbing)

        game.handle(.reset)
        #expect(!game.isGrabbing)
        #expect(game.player.depth == 2)
    }

    // MARK: - Checkpoint 22: AirDrop and native .pnm level files

    @Test
    func nativeFileRoundTripPreservesEntireBoard() throws {
        var board = Level(width: 16, height: 16)
        board.setCell(x: 0, y: 15, cell: .block(colorIndex: 1))
        board.setCell(x: 3, y: 0, cell: .block(colorIndex: 4))
        board.setCell(
            x: 6, y: 8,
            cell: .block(colorIndex: 2, pullDepth: 2, groupID: 7)
        )
        let original = SavedCustomLevel(
            id: UUID(),
            name: "AirDrop Test",
            level: board,
            goalColumn: 3,
            savedAt: Date.distantPast
        )

        let data = try LevelFileCodec.encode(original)
        let received = try LevelFileCodec.decode(data)

        #expect(received.name == original.name)
        #expect(received.level == original.level)
        #expect(received.goalColumn == original.goalColumn)
        #expect(received.id != original.id)
        #expect(received.level.cell(x: 6, y: 8)?.groupID == 7)
        #expect(received.level.cell(x: 6, y: 8)?.pullDepth == 2)
    }

    @Test
    func nativeFileRejectsUnsupportedVersion() throws {
        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Version Test",
            level: LevelEditorDraft().level,
            goalColumn: LevelEditorDraft().goalColumn,
            savedAt: Date()
        )
        let data = try LevelFileCodec.encode(saved)
        guard var json = try JSONSerialization.jsonObject(with: data)
            as? [String: Any] else {
            Issue.record("Couldn't read encoded JSON")
            return
        }
        json["version"] = 999
        let changed = try JSONSerialization.data(withJSONObject: json)

        #expect(throws: LevelFileError.unsupportedVersion) {
            try LevelFileCodec.decode(changed)
        }
    }

    @Test
    func nativeFileRejectsDamagedAndOversizedPayloads() {
        #expect(throws: LevelFileError.invalidFile) {
            try LevelFileCodec.decode(Data("not a level".utf8))
        }

        #expect(throws: LevelFileError.fileTooLarge) {
            try LevelFileCodec.decode(
                Data(repeating: 0, count: LevelFileCodec.maxFileBytes + 1)
            )
        }
    }

    @Test
    func nativeFileRejectsInvalidGoalAndWrongSignature() throws {
        let draft = LevelEditorDraft()
        let saved = SavedCustomLevel(
            id: UUID(), name: "Tampering",
            level: draft.level, goalColumn: draft.goalColumn,
            savedAt: Date()
        )
        let data = try LevelFileCodec.encode(saved)
        guard var json = try JSONSerialization.jsonObject(with: data)
            as? [String: Any] else {
            Issue.record("Couldn't read encoded JSON")
            return
        }

        json["goalColumn"] = 500
        let wrongGoal = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: LevelFileError.invalidFile) {
            try LevelFileCodec.decode(wrongGoal)
        }

        json["goalColumn"] = draft.goalColumn
        json["format"] = "NotPushNMove"
        let wrongSignature = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: LevelFileError.invalidFile) {
            try LevelFileCodec.decode(wrongSignature)
        }
    }

    @Test
    func nativeFileRejectsUnsupportedCellData() {
        var level = LevelEditorDraft().level
        level.setCell(
            x: 0, y: 1,
            cell: .block(colorIndex: 200, pullDepth: 4)
        )
        let levelWithInvalidCell = SavedCustomLevel(
            id: UUID(), name: "Invalid Cell",
            level: level, goalColumn: 2, savedAt: Date()
        )
        #expect(throws: LevelFileError.invalidLevel) {
            try LevelFileCodec.encode(levelWithInvalidCell)
        }
    }

    @Test
    func nativeFileImportCreatesIndependentSavedCopy() throws {
        let suite = "PushNMove.NativeImport.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let library = CustomLevelLibrary(defaults: defaults)
        guard let original = library.save(
            named: "Import Test", draft: LevelEditorDraft()
        ) else {
            Issue.record("Could not save test level")
            return
        }

        let received = try LevelFileCodec.decode(
            LevelFileCodec.encode(original)
        )
        guard let imported = library.importShared(received) else {
            Issue.record("Could not import test file")
            return
        }

        #expect(library.savedLevels.count == 2)
        #expect(imported.id != original.id)
        #expect(imported.level == original.level)
        #expect(imported.goalColumn == original.goalColumn)
    }

    @Test
    func nativeFileExportCreatesReadablePNMFile() throws {
        let draft = LevelEditorDraft()
        let saved = SavedCustomLevel(
            id: UUID(), name: "Level / With : Slashes",
            level: draft.level, goalColumn: draft.goalColumn,
            savedAt: Date()
        )

        let url = try LevelFileCodec.makeTemporaryShareURL(for: saved)
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(url.pathExtension == "pnm")
        #expect(!url.lastPathComponent.contains("/"))
        let received = try LevelFileCodec.read(from: url)
        #expect(received.level == saved.level)
        #expect(received.name == saved.name)
    }

    @Test
    func nativeFileReadRejectsIncorrectExtension() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("not-a-level.txt")
        #expect(throws: LevelFileError.invalidFile) {
            try LevelFileCodec.read(from: url)
        }
    }

    // MARK: - Checkpoint 23: invisible split-screen touch interpretation

    @Test
    func touchRegionsStaySplitAtTheScreenMidpoint() {
        #expect(InvisibleTouchRules.region(for: 0, width: 400) == .movement)
        #expect(InvisibleTouchRules.region(for: 199, width: 400) == .movement)
        #expect(InvisibleTouchRules.region(for: 200, width: 400) == .action)
        #expect(InvisibleTouchRules.region(for: 399, width: 400) == .action)
    }

    @Test
    func touchMovementRequiresDeadZone() {
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 0, height: 0)
        ) == nil)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 17, height: -17)
        ) == nil)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 0, height: -18)
        ) == .up)
    }

    @Test
    func touchVerticalDragsMapToTowardAndAway() {
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 5, height: -55)
        ) == .up)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: -4, height: 50)
        ) == .down)
    }

    @Test
    func touchHorizontalDragsMapToLeftAndRight() {
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: -80, height: 2)
        ) == .left)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 76, height: -8)
        ) == .right)
    }

    @Test
    func touchDiagonalDragsChooseDominantAxis() {
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: -45, height: -22)
        ) == .left)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 20, height: 42)
        ) == .down)
        #expect(InvisibleTouchRules.direction(
            for: CGSize(width: 35, height: -35)
        ) == .up)
    }

    @Test
    func touchQuickRightTapQualifiesAsJump() {
        #expect(InvisibleTouchRules.isTap(duration: 0.1, travel: 0))
        #expect(InvisibleTouchRules.isTap(duration: 0.2, travel: 28))
        #expect(!InvisibleTouchRules.isTap(duration: 0.1, travel: 29))
    }

    @Test
    func touchLongRightPressIsNotMistakenForTap() {
        let threshold = InvisibleTouchRules.holdDuration
        #expect(!InvisibleTouchRules.isHold(duration: threshold - 0.01))
        #expect(InvisibleTouchRules.isHold(duration: threshold))
        #expect(!InvisibleTouchRules.isTap(duration: threshold, travel: 0))
    }

    @Test
    func touchRepeatingMovementRespectsCadence() {
        let repeatAt = InvisibleTouchRules.moveRepeatInterval
        #expect(!InvisibleTouchRules.shouldRepeat(
            last: 10, now: 10 + repeatAt - 0.01
        ))
        #expect(InvisibleTouchRules.shouldRepeat(
            last: 10, now: 10 + repeatAt + 0.01
        ))
    }

    @Test
    func controlModesKeepClassicButtonsAsFallback() {
        #expect(GameControlMode.allCases.count == 4)
        #expect(GameControlMode.invisible.rawValue == "invisible")
        #expect(GameControlMode.joystick.rawValue == "joystick")
        #expect(GameControlMode.buttons.rawValue == "buttons")
        #expect(GameControlMode.tapToMove.rawValue == "tapToMove")
    }

    // MARK: - Checkpoint 24: Quaternius character animation states

    @Test
    func characterPoseRestingStatesFollowGrabAndLevelCompletion() {
        #expect(CharacterMotion.restingPose(isGrabbing: false, isComplete: false) == .idle)
        #expect(CharacterMotion.restingPose(isGrabbing: true, isComplete: false) == .grab)
        #expect(CharacterMotion.restingPose(isGrabbing: true, isComplete: true) == .celebrate)
    }

    @Test
    func characterWalkingRequiresActualMovement() {
        let before = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        var next = before
        next.column = 3
        #expect(CharacterMotion.pose(
            for: .move(.right), before: before, after: next,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: false, isComplete: false
        ) == .walk)
        #expect(CharacterMotion.pose(
            for: .move(.left), before: before, after: before,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: false, isComplete: false
        ) == .idle)
    }

    @Test
    func characterDistinguishesJumpAndFallFromElevation() {
        let before = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        var jumped = before
        jumped.elevation = 1
        var fell = before
        fell.elevation = -1
        #expect(CharacterMotion.pose(
            for: .jump, before: before, after: jumped,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: false, isComplete: false
        ) == .jump)
        #expect(CharacterMotion.pose(
            for: .move(.right), before: jumped, after: before,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: false, isComplete: false
        ) == .fall)
    }

    @Test
    func characterGripChangesPoseWithoutChangingGrid() {
        let player = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        #expect(CharacterMotion.pose(
            for: .grab, before: player, after: player,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: true, isComplete: false
        ) == .grab)
        #expect(CharacterMotion.pose(
            for: .releaseGrab, before: player, after: player,
            levelChanged: false, wasGrabbing: true,
            isGrabbing: false, isComplete: false
        ) == .idle)
    }

    @Test
    func characterShowsPushAndPullWhileHoldingBlock() {
        let player = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        #expect(CharacterMotion.pose(
            for: .move(.up), before: player, after: player,
            levelChanged: true, wasGrabbing: true,
            isGrabbing: true, isComplete: false
        ) == .push)
        #expect(CharacterMotion.pose(
            for: .move(.down), before: player, after: player,
            levelChanged: true, wasGrabbing: true,
            isGrabbing: true, isComplete: false
        ) == .pull)
    }

    @Test
    func characterFailedBlockMovementKeepsGrabPose() {
        let player = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        #expect(CharacterMotion.pose(
            for: .move(.up), before: player, after: player,
            levelChanged: false, wasGrabbing: true,
            isGrabbing: true, isComplete: false
        ) == .grab)
    }

    @Test
    func characterWinTakesPriorityOverOtherAnimation() {
        let player = PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        #expect(CharacterMotion.pose(
            for: .jump, before: player, after: player,
            levelChanged: false, wasGrabbing: false,
            isGrabbing: false, isComplete: true
        ) == .celebrate)
    }

    @Test
    func quaterniusClipAliasesMatchActualEmbeddedNames() {
        let packClips = [
            "Death", "Defeat", "Idle", "Jump", "PickUp", "Punch",
            "RecieveHit", "Roll", "Run", "Run_Carry", "SitDown",
            "StandUp", "Victory", "Walk", "Walk_Carry"
        ]
        #expect(CharacterMotion.preferredClipName(
            for: .idle, from: packClips
        ) == "Idle")
        #expect(CharacterMotion.preferredClipName(
            for: .walk, from: packClips
        ) == "Walk")
        #expect(CharacterMotion.preferredClipName(
            for: .grab, from: packClips
        ) == "PickUp")
        #expect(CharacterMotion.preferredClipName(
            for: .push, from: packClips
        ) == "Walk_Carry")
        #expect(CharacterMotion.preferredClipName(
            for: .jump, from: packClips
        ) == "Jump")
        #expect(CharacterMotion.preferredClipName(
            for: .celebrate, from: packClips
        ) == "Victory")
    }

    @Test
    func quaterniusAliasesHandleMissingOrPrefixedClips() {
        #expect(CharacterMotion.preferredClipName(
            for: .idle, from: []
        ) == nil)
        #expect(CharacterMotion.preferredClipName(
            for: .walk, from: ["Character_Walk"]
        ) == "Character_Walk")
        #expect(CharacterMotion.preferredClipName(
            for: .land, from: ["Stand_Up"]
        ) == "Stand_Up")
    }

    // MARK: - Recovered character contact and fall regressions

    @Test
    func originalPushPositionSnapsToReachableFrontFace() {
        let level = Level(width: 5, height: 5)
        let player = PlayerState(
            column: 2, depth: 2, elevation: 0, facing: .up
        )
        let logical = BoardRenderer.playerPosition(
            for: player, in: level
        )
        let board = Entity()
        let actor = Entity()
        board.addChild(actor)

        CharacterActor.update(
            actor,
            for: player,
            in: level,
            isAtReachableSurface: true,
            visualOffset: .zero,
            pose: .push
        )

        let reach = BoardRenderer.blockSize * 0.76
        #expect(abs(actor.position.z - (logical.z - reach)) < 0.0001)
        #expect(abs(actor.position.x - logical.x) < 0.0001)
        #expect(abs(actor.position.y - logical.y) < 0.0001)
    }

    @Test
    func originalPullUsesTheCorrectSideContactOffset() {
        let level = Level(width: 5, height: 5)
        let player = PlayerState(
            column: 2, depth: 2, elevation: 0, facing: .left
        )
        let logical = BoardRenderer.playerPosition(
            for: player, in: level
        )
        let board = Entity()
        let actor = Entity()
        board.addChild(actor)

        CharacterActor.update(
            actor,
            for: player,
            in: level,
            isAtReachableSurface: true,
            visualOffset: .zero,
            pose: .pull
        )

        let reach = BoardRenderer.blockSize * 0.76
        #expect(abs(actor.position.x - (logical.x - reach)) < 0.0001)
        #expect(abs(actor.position.z - logical.z) < 0.0001)
    }

    @Test
    func originalLandingOffsetIsKeptSeparateFromReachContact() {
        let level = Level(width: 5, height: 5)
        let player = PlayerState(
            column: 2, depth: 2, elevation: 0, facing: .up
        )
        let logical = BoardRenderer.playerPosition(
            for: player, in: level
        )
        let landing = SIMD3<Float>(
            0, 0, -BoardRenderer.depthStep * 0.4
        )
        let board = Entity()
        let actor = Entity()
        board.addChild(actor)

        CharacterActor.update(
            actor,
            for: player,
            in: level,
            isAtReachableSurface: false,
            visualOffset: landing,
            pose: .push
        )

        #expect(abs(actor.position.z
            - (logical.z - BoardRenderer.depthStep * 0.4)) < 0.0001)
    }

    @Test
    func fallingVisualUsesHeldAirborneJumpPose() {
        #expect(CharacterMotion.preferredClipName(
            for: .fall, from: ["Jump", "Idle"]
        ) == "Jump")
        #expect(CharacterActor.fallingPoseProgress > 0.5)
        #expect(CharacterActor.fallingPoseProgress < 1)
        #expect(CharacterMotion.preferredClipName(
            for: .jump, from: ["Jump", "Idle"]
        ) == "Jump")
        #expect(CharacterMotion.preferredClipName(
            for: .grab, from: ["PickUp", "Shoot_OneHanded"]
        ) == "Shoot_OneHanded")
    }

    // MARK: - Checkpoint 25: perspective camera controls

    @Test
    func cameraModesCycleWithoutChangingPuzzleInputs() {
        #expect(GameCameraMode.allCases.count == 3)
        #expect(GameCameraMode.front.next == .left)
        #expect(GameCameraMode.left.next == .right)
        #expect(GameCameraMode.right.next == .front)
    }

    @Test
    func cameraAnglesInspectBothSidesOfThePuzzle() {
        let level = Level(width: 5, height: 2)
        let front = GameCamera.eye(for: .front, level: level)
        let left = GameCamera.eye(for: .left, level: level)
        let right = GameCamera.eye(for: .right, level: level)

        #expect(left.x < 0)
        #expect(right.x > 0)
        #expect(abs(left.x + right.x) < 0.0001)
        #expect(front.z > 0)
        #expect(left.z > 0 && right.z > 0)
        #expect(left.y > front.y && right.y > front.y)
    }

    @Test
    func cameraDistanceAccommodatesLargerBoards() {
        let small = Level(width: 5, height: 2)
        let large = Level(width: 16, height: 16)
        #expect(GameCamera.distance(for: small) >= 1.05)
        #expect(GameCamera.distance(for: large) > GameCamera.distance(for: small))
    }

    @Test
    func changingCameraPoseDoesNotChangeGameState() {
        let game = LevelCatalog.makeGame(for: 1)
        let player = game.player
        let board = game.level
        let count = game.moveCount

        for mode in GameCameraMode.allCases {
            _ = GameCamera.eye(for: mode, level: board)
            _ = GameCamera.focus(for: board)
        }

        #expect(game.player == player)
        #expect(game.level == board)
        #expect(game.moveCount == count)
    }

    // MARK: - Checkpoint 35.1: backboard and camera refinement

    @Test
    func backboardScalesAndStaysBehindRetractedBlocks() {
        let small = Level(width: 3, height: 2)
        let large = Level(width: 12, height: 15)
        let smallSize = BackboardRenderer.dimensions(for: small)
        let largeSize = BackboardRenderer.dimensions(for: large)

        #expect(largeSize.width > smallSize.width)
        #expect(largeSize.height > smallSize.height)
        #expect(BackboardRenderer.frontZ < -BoardRenderer.blockSize / 2)
        #expect(smallSize.centerZ < BackboardRenderer.frontZ)
    }

    @Test
    func boardContainsExactlyOnePresentationOnlyBackboard() {
        let board = BoardRenderer.makeBoard(from: Level(width: 5, height: 3))
        let backboards = board.children.filter {
            $0.name == BackboardRenderer.rootName
        }

        #expect(backboards.count == 1)
        #expect(backboards[0].findEntity(named: BackboardRenderer.panelName) != nil)
        #expect(backboards[0].components[CollisionComponent.self] == nil)
    }

    @Test
    func refinedCameraUsesLongLensFramingAndSymmetricAngles() {
        let level = Level(width: 10, height: 6)
        let left = GameCamera.eye(for: .left, level: level)
        let right = GameCamera.eye(for: .right, level: level)

        #expect(GameCamera.fieldOfViewDegrees < 60)
        #expect(GameCamera.distance(for: level) >= 1.72)
        #expect(abs(left.x + right.x) < 0.0001)
        #expect(abs(left.y - right.y) < 0.0001)
        #expect(abs(left.z - right.z) < 0.0001)
    }

    @Test
    func cameraLeavesClearanceForMaximumBlockExtension() {
        let level = Level(width: 16, height: 16)
        let cameraZ = GameCamera.eye(for: .front, level: level).z
        let maximumFrontZ = BoardRenderer.frontZ(for: 3)

        #expect(cameraZ - maximumFrontZ > 1)
        #expect(maximumFrontZ == BoardRenderer.blockSize / 2
            + 3 * BoardRenderer.depthStep)
    }

    @Test
    func followCameraDeadZoneIgnoresSmallRenderedMotion() {
        let level = Level(width: 8, height: 8)
        let initial = SIMD3<Float>(0, 0, 0.07)
        let player = SIMD3<Float>(
            GameCamera.horizontalDeadZone * 0.5,
            GameCamera.verticalDeadZone * 0.5,
            0.06
        )
        let next = GameCamera.followFocus(
            previous: initial,
            renderedPlayerPosition: player,
            level: level
        )

        #expect(abs(next.x - initial.x) < 0.0001)
        #expect(abs(next.y - initial.y) < 0.0001)
    }

    @Test
    func followCameraTracksRenderedWaypointsAndClampsToBoard() {
        let level = Level(width: 6, height: 10)
        let initial = GameCamera.fixedFocus(for: level)
        let first = GameCamera.followFocus(
            previous: initial,
            renderedPlayerPosition: [10, 10, 0.36],
            level: level
        )
        let bounds = GameCamera.focusBounds(for: level)

        #expect(first.x == bounds.maximum.x)
        #expect(first.y == bounds.maximum.y)
        #expect(first.z <= bounds.maximum.z)

        let rewindWaypoint = GameCamera.followFocus(
            previous: first,
            renderedPlayerPosition: [-10, -10, 0.06],
            level: level
        )
        #expect(rewindWaypoint.x == bounds.minimum.x)
        #expect(rewindWaypoint.y == bounds.minimum.y)
        #expect(GameCamera.followDuration(from: first, to: rewindWaypoint)
            == GameCamera.longFollowTransitionDuration)
    }

    @Test
    func cameraTrackingModeRoundTripsForPreferenceStorage() {
        for mode in CameraTrackingMode.allCases {
            #expect(CameraTrackingMode(rawValue: mode.rawValue) == mode)
        }
        #expect(CameraTrackingMode.fixed.next == .follow)
        #expect(CameraTrackingMode.follow.next == .fixed)
    }

    @Test
    func cameraReframesAcrossWideAndTallLevelTransitions() {
        let wide = Level(width: 16, height: 3)
        let tall = Level(width: 3, height: 16)

        #expect(GameCamera.spans(for: wide).x > GameCamera.spans(for: tall).x)
        #expect(GameCamera.spans(for: tall).y > GameCamera.spans(for: wide).y)
        #expect(GameCamera.distance(for: wide) > 1.72)
        #expect(GameCamera.distance(for: tall) > 1.72)
    }

    // MARK: - Checkpoint 26: stage backdrop and animated block geometry

    @Test
    func gardenStageScalesWithTheLevelWithoutChangingGridSize() {
        let small = Level(width: 5, height: 2)
        let large = Level(width: 16, height: 16)
        let smallStage = StageEnvironment.dimensions(for: small)
        let largeStage = StageEnvironment.dimensions(for: large)

        #expect(smallStage.platformWidth > smallStage.boardWidth)
        #expect(largeStage.platformWidth > largeStage.boardWidth)
        #expect(largeStage.platformWidth > smallStage.platformWidth)
        #expect(largeStage.backdropWidth >= smallStage.backdropWidth)
        #expect(largeStage.backdropHeight >= smallStage.backdropHeight)
        #expect(smallStage.platformDepth > Float(3) * BoardRenderer.depthStep)
    }

    @Test
    func sceneryFloorAlignsWithLogicalPlayerFloor() {
        let level = Level(width: 5, height: 2)
        let d = StageEnvironment.dimensions(for: level)
        let player = PlayerState(
            column: 2, depth: 1, elevation: 0, facing: .up
        )
        let center = BoardRenderer.playerPosition(for: player, in: level)
        let sphereRadius = BoardRenderer.blockSize * 0.34

        #expect(abs((center.y - sphereRadius) - d.floorY) < 0.0001)
    }

    @Test
    func blockLengthsGrowOneDepthStepAtATime() {
        let start = GroupRenderer.blockLength(for: 0)
        let first = GroupRenderer.blockLength(for: 1)
        let last = GroupRenderer.blockLength(for: 3)

        #expect(abs((first - start) - BoardRenderer.depthStep) < 0.0001)
        #expect(abs((last - start) - 3 * BoardRenderer.depthStep) < 0.0001)
    }

    @Test
    func pulledBlockFrontFaceStartsAtItsOldLocationBeforeTween() {
        let oldDepth: UInt8 = 0
        let nextDepth: UInt8 = 3
        let oldCenter = BoardRenderer.centerZ(for: oldDepth)
        let oldLength = GroupRenderer.blockLength(for: oldDepth)
        let newLength = GroupRenderer.blockLength(for: nextDepth)
        let startingScale = GroupRenderer.relativeDepthScale(
            from: oldDepth, to: nextDepth
        )

        let oldFront = oldCenter + oldLength / 2
        let scaledNewFront = oldCenter + newLength * startingScale / 2

        #expect(abs(oldFront - scaledNewFront) < 0.0001)
        #expect(startingScale > 0 && startingScale < 1)
    }

    @Test
    func blockVisualIdentityIsStableAcrossPullDepths() {
        let positions = [
            GridCellPosition(x: 1, y: 1),
            GridCellPosition(x: 1, y: 2)
        ]
        let resting = BlockVisualRegion(
            cells: positions, colorIndex: 2, pullDepth: 0
        )
        let pulled = BlockVisualRegion(
            cells: positions, colorIndex: 2, pullDepth: 3
        )

        #expect(GroupRenderer.name(for: resting) == GroupRenderer.name(for: pulled))
    }

    @Test
    func backwardsPushUsesTheSameScaleMathAsForwardPull() {
        let outward = GroupRenderer.relativeDepthScale(from: 1, to: 3)
        let inward = GroupRenderer.relativeDepthScale(from: 3, to: 1)

        #expect(outward < 1)
        #expect(inward > 1)
        #expect(abs(outward * inward - 1) < 0.0001)
    }

    // MARK: - Checkpoint 27: lighting, goal flag, and visual effects

    @Test
    func gardenLightingUsesAKeyAndASofterFill() {
        #expect(StageLighting.keyIntensity > StageLighting.fillIntensity)
        #expect(StageLighting.fillIntensity > 0)
        let lights = StageLighting.make()
        #expect(lights.name == StageLighting.rootName)
        #expect(lights.children.count == 2)
        #expect(lights.children.contains(where: { $0.name == "WarmSunKey" }))
        #expect(lights.children.contains(where: { $0.name == "CoolSkyFill" }))
    }

    @Test
    func goalFlagBaseMatchesTheLogicalFloor() {
        let level = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 0)
        let base = GoalFlag.basePosition(for: goal, in: level)
        let logical = BoardRenderer.playerPosition(
            for: PlayerState(
                column: goal.column,
                depth: goal.depth,
                elevation: goal.elevation,
                facing: .up
            ),
            in: level
        )
        #expect(abs(base.y - (logical.y - BoardRenderer.blockSize * 0.34)) < 0.0001)
        #expect(abs(base.x - logical.x) < 0.0001)
        #expect(abs(base.z - logical.z) < 0.0001)
    }

    @Test
    func goalFlagContainsAllVisiblePartsAndReusableCelebration() {
        let level = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 1)
        let flag = GoalFlag.make(for: goal, in: level)

        #expect(flag.name == GoalFlag.rootName)
        #expect(flag.findEntity(named: "FlagPole") != nil)
        #expect(flag.findEntity(named: "FlagPennant") != nil)
        #expect(flag.findEntity(named: "FlagBase") != nil)
        #expect(GoalFlag.displayHeight < BoardRenderer.blockSize)
        #expect(flag.findEntity(named: GoalFlag.visualName) != nil)
        #expect(flag.findEntity(named: GoalFlag.celebrationName)?.parent === flag)

        let burst = flag.findEntity(named: GoalFlag.celebrationName)
        #expect(burst != nil)
        #expect(burst?.children.count == GoalFlag.particleCount)
        #expect(burst?.isEnabled == false)
    }

    @Test
    func goalFlagVisualShrinksWithoutMovingTheLogicalGoal() {
        let level = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 1)
        let expectedBase = GoalFlag.basePosition(for: goal, in: level)
        let flag = GoalFlag.make(for: goal, in: level)

        #expect(flag.position == expectedBase)
        #expect(GoalFlag.visualScale < 1)
        #expect(abs(GoalFlag.displayHeight - 0.07155) < 0.0001)

        let graphic = flag.findEntity(named: GoalFlag.visualName)
        #expect(graphic != nil)
        #expect(abs((graphic?.scale.x ?? 0) - GoalFlag.visualScale) < 0.0001)
    }

    @Test
    func importedCharacterRetainsCompactPrototypeProportions() {
        let scale = CharacterSizing.scale(
            referenceHeight: CharacterSizing.referenceSourceHeight,
            blockSize: BoardRenderer.blockSize
        )
        let renderedHeight =
            scale * CharacterSizing.referenceSourceHeight

        #expect(CharacterSizing.targetHeightInBlocks == 0.28)
        #expect(abs(
            renderedHeight
                - BoardRenderer.blockSize * CharacterSizing.targetHeightInBlocks
        ) < 0.0001)
    }

    // MARK: - Raised flag is collected by walking to its current tip

    @Test
    func walkingBehindAnExtendedGoalFlagDoesNotFinishLevel() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )
        let player = PlayerState(
            column: 2, depth: 1, elevation: 2, facing: .up
        )
        let game = GameState(
            level: board, start: player,
            goal: LevelGoal(column: 2, depth: 1, elevation: 2)
        )

        #expect(!game.isComplete)
        game.handle(.move(.up))
        #expect(game.player.depth == 0)
        #expect(!game.isComplete)
        game.handle(.move(.down))
        #expect(game.player.depth == 1)
        #expect(!game.isComplete)
        game.handle(.move(.down))
        #expect(game.player.depth == 2)
        #expect(game.isComplete)
    }

    @Test
    func landingOnTopOfFlagBlockRequiresWalkingToPole() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )
        let game = GameState(
            level: board,
            start: PlayerState(
                column: 2, depth: 2, elevation: 1, facing: .up
            ),
            goal: LevelGoal(column: 2, depth: 1, elevation: 2)
        )

        game.handle(.jump)
        #expect(game.player.depth == 1)
        #expect(game.player.elevation == 2)
        #expect(!game.isComplete)
        game.handle(.move(.up))
        #expect(game.player.depth == 0)
        #expect(!game.isComplete)
        game.handle(.move(.down))
        #expect(game.isComplete)
    }

    @Test
    func hiddenFlagNeverCountsAsReached() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 0)
        )
        let goal = LevelGoal(column: 2, depth: 1, elevation: 2)
        let player = PlayerState(
            column: 2, depth: 0, elevation: 2, facing: .up
        )
        let game = GameState(level: board, start: player, goal: goal)

        #expect(goal.flagBlockCell(in: board)
            == GridCellPosition(x: 2, y: 0))
        #expect(!goal.isAtRaisedFlag(by: player, in: board))
        #expect(!game.isComplete)
    }

    @Test
    func flagAtDepthThreeCannotBeCollectedAtOldDepthOne() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 3)
        )
        let game = GameState(
            level: board,
            start: PlayerState(
                column: 2, depth: 1, elevation: 2, facing: .down
            ),
            goal: LevelGoal(column: 2, depth: 1, elevation: 2)
        )

        game.handle(.move(.down))
        #expect(game.player.depth == 2)
        #expect(!game.isComplete)
        game.handle(.move(.down))
        #expect(game.player.depth == 3)
        #expect(game.isComplete)
    }

    @Test
    func walkingSidewaysToVisibleFlagCanFinishLevel() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )
        board.setCell(
            x: 3, y: 0,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )
        let game = GameState(
            level: board,
            start: PlayerState(
                column: 3, depth: 2, elevation: 2, facing: .left
            ),
            goal: LevelGoal(column: 2, depth: 1, elevation: 2)
        )

        #expect(!game.isComplete)
        game.handle(.move(.left))
        #expect(game.player.column == 2)
        #expect(game.isComplete)
    }

    @Test
    func undoAndResetRestoreUncollectedFlagState() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )
        let player = PlayerState(
            column: 2, depth: 1, elevation: 2, facing: .down
        )
        let game = GameState(
            level: board, start: player,
            goal: LevelGoal(column: 2, depth: 1, elevation: 2)
        )

        game.handle(.move(.down))
        #expect(game.isComplete)
        game.handle(.undo)
        #expect(!game.isComplete)
        #expect(game.player == player)
        game.handle(.move(.down))
        #expect(game.isComplete)
        game.handle(.reset)
        #expect(!game.isComplete)
        #expect(game.player == player)
    }

    @Test
    func standaloneGoalKeepsItsOriginalFinishRules() {
        let board = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 0)
        let player = PlayerState(
            column: 2, depth: 1, elevation: 0, facing: .up
        )
        let game = GameState(level: board, start: player, goal: goal)

        #expect(goal.flagBlockCell(in: board) == nil)
        #expect(goal.isReached(by: player))
        #expect(game.isComplete)
    }

    // MARK: - Goal face marker and retractable flag

    @Test
    func goalBlockUsesTheCellBelowTheWinningPosition() {
        var level = Level(width: 5, height: 2)
        level.setCell(
            x: 3, y: 0,
            cell: .block(colorIndex: 1)
        )
        let goal = LevelGoal(column: 3, depth: 1, elevation: 2)

        #expect(GoalFlag.goalBlockCell(
            for: goal, in: level
        ) == GridCellPosition(x: 3, y: 0))
        #expect(GoalFlag.facePosition(for: goal, in: level) != nil)
    }

    @Test
    func retractedGoalShowsFaceSymbolButHidesFlag() {
        var level = Level(width: 5, height: 2)
        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 2, pullDepth: 0)
        )
        let goal = LevelGoal(column: 2, depth: 1, elevation: 2)
        let entity = GoalFlag.make(for: goal, in: level)

        #expect(entity.findEntity(named: GoalFlag.faceBadgeName) != nil)
        #expect(entity.findEntity(named: "GoalBadgePlate") != nil)
        #expect(entity.findEntity(named: "GoalBadgeMark") != nil)
        #expect(entity.findEntity(named: "GoalVisualDepth_0") != nil)
        #expect(
            (entity.findEntity(named: GoalFlag.visualName)?.scale.x ?? 1)
            < 0.01
        )
    }

    @Test
    func extendedGoalPresentsFlagOnFurthestFrontFace() {
        var level = Level(width: 5, height: 2)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 2)

        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 0)
        )
        let initial = GoalFlag.facePosition(for: goal, in: level)

        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 3)
        )
        let extended = GoalFlag.facePosition(for: goal, in: level)
        let entity = GoalFlag.make(for: goal, in: level)

        #expect(initial != nil)
        #expect(extended != nil)
        #expect(abs(
            (extended?.z ?? 0) - (initial?.z ?? 0)
                - BoardRenderer.depthStep * 3
        ) < 0.0001)
        #expect(entity.position == (extended ?? .zero))
        #expect(entity.findEntity(named: "GoalVisualDepth_3") != nil)
        #expect(abs(
            (entity.findEntity(named: GoalFlag.visualName)?.scale.x ?? 0)
                - GoalFlag.visualScale
        ) < 0.0001)
    }

    @Test
    func goalVisualUpdatesDepthAndGoalLogicTracksItsFrontFace() {
        var level = Level(width: 5, height: 2)
        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 0)
        )
        let goal = LevelGoal(column: 2, depth: 1, elevation: 2)
        let entity = GoalFlag.make(for: goal, in: level)
        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )

        GoalFlag.sync(entity, for: goal, in: level)

        #expect(entity.findEntity(named: "GoalVisualDepth_1") != nil)
        #expect(goal.isAtRaisedFlag(by: PlayerState(
            column: 2, depth: 1, elevation: 2, facing: .up
        ), in: level))
        #expect(!goal.isAtRaisedFlag(by: PlayerState(
            column: 2, depth: 0, elevation: 2, facing: .up
        ), in: level))

        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )
        GoalFlag.sync(entity, for: goal, in: level)
        #expect(entity.findEntity(named: "GoalVisualDepth_2") != nil)
        #expect(!goal.isAtRaisedFlag(by: PlayerState(
            column: 2, depth: 1, elevation: 2, facing: .up
        ), in: level))
        #expect(goal.isAtRaisedFlag(by: PlayerState(
            column: 2, depth: 2, elevation: 2, facing: .up
        ), in: level))
    }

    @Test
    func groundGoalUsesPreviousStandaloneMarker() {
        let level = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 0)
        let marker = GoalFlag.make(for: goal, in: level)

        #expect(GoalFlag.goalBlockCell(for: goal, in: level) == nil)
        #expect(marker.findEntity(named: GoalFlag.faceBadgeName) == nil)
        #expect(marker.position
            == GoalFlag.basePosition(for: goal, in: level))
    }

    @Test
    func completionAnimationCanBeResetWithoutAffectingTheGoal() {
        let level = Level(width: 5, height: 3)
        let goal = LevelGoal(column: 2, depth: 1, elevation: 1)
        let flag = GoalFlag.make(for: goal, in: level)

        GoalFlag.setCompleted(true, on: flag)
        #expect(flag.findEntity(named: GoalFlag.celebrationName)?.isEnabled == true)
        GoalFlag.setCompleted(false, on: flag)
        #expect(flag.findEntity(named: GoalFlag.celebrationName)?.isEnabled == false)
        #expect(goal.isReached(by: PlayerState(
            column: 2, depth: 1, elevation: 1, facing: .down
        )))
    }

    @Test
    func blockSparklesSitAheadOfTheChangingFrontFace() {
        let initial = GroupRenderer.sparkleFrontOffset(for: 0)
        let extended = GroupRenderer.sparkleFrontOffset(for: 3)
        #expect(initial > GroupRenderer.blockLength(for: 0) / 2)
        #expect(extended > GroupRenderer.blockLength(for: 3) / 2)
        #expect(extended > initial)
        #expect(GroupRenderer.sparkleCount == 5)
    }

    // MARK: - Checkpoint 28: animated virtual joystick

    @Test
    func visibleJoystickRetainsSavedControlIdentifiers() {
        #expect(GameControlMode(rawValue: "invisible") == .invisible)
        #expect(GameControlMode(rawValue: "buttons") == .buttons)
        #expect(GameControlMode(rawValue: "joystick") == .joystick)
        #expect(GameControlMode.joystick.title.contains("Joystick"))
    }

    @Test
    func visibleJoystickUsesTheSameFourDirectionsAsGridMovement() {
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 0, height: -45)
        ) == .up)
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 0, height: 45)
        ) == .down)
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: -45, height: 0)
        ) == .left)
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 45, height: 0)
        ) == .right)
    }

    @Test
    func visibleJoystickIgnoresSmallAccidentalTouchMovement() {
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 8, height: 8)
        ) == nil)
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 18, height: 0)
        ) == .right)
    }

    @Test
    func visibleJoystickDiagonalsPrioritizeDominantAxis() {
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 46, height: -22)
        ) == .right)
        #expect(VisibleJoystickRules.direction(
            for: CGSize(width: 20, height: -44)
        ) == .up)
    }

    @Test
    func visibleJoystickKnobIsClampedInsideTheRing() {
        let offset = VisibleJoystickRules.thumbOffset(
            for: CGSize(width: 1000, height: 0)
        )
        #expect(abs(offset.x - VisibleJoystickRules.maxTravel) < 0.001)
        #expect(abs(offset.y) < 0.001)

        let diagonal = VisibleJoystickRules.thumbOffset(
            for: CGSize(width: 100, height: -100)
        )
        #expect(hypot(diagonal.x, diagonal.y)
            <= VisibleJoystickRules.maxTravel + 0.001)
    }

    @Test
    func visibleJoystickRecentersAndPreservesNearbyMovement() {
        let neutral = VisibleJoystickRules.thumbOffset(for: .zero)
        let close = VisibleJoystickRules.thumbOffset(
            for: CGSize(width: 12, height: -6)
        )
        #expect(neutral == .zero)
        #expect(abs(close.x - 12) < 0.001)
        #expect(abs(close.y + 6) < 0.001)
        #expect(VisibleJoystickRules.size > VisibleJoystickRules.thumbSize)
    }

    @Test
    func visibleJoystickRepeatsAtTheSameCadenceAsInvisibleTouch() {
        let deadline = InvisibleTouchRules.moveRepeatInterval
        #expect(!InvisibleTouchRules.shouldRepeat(
            last: 4, now: 4 + deadline * 0.5
        ))
        #expect(InvisibleTouchRules.shouldRepeat(
            last: 4, now: 4 + deadline + 0.01
        ))
    }

    // MARK: - Movement pace and block sparkle placement

    @Test
    func heldMovementHasDeliberatePuzzleStepCadence() {
        #expect(abs(InvisibleTouchRules.moveRepeatInterval - 0.45) < 0.0001)
        #expect(!InvisibleTouchRules.shouldRepeat(last: 0, now: 0.27))
        #expect(!InvisibleTouchRules.shouldRepeat(last: 0, now: 0.44))
        #expect(InvisibleTouchRules.shouldRepeat(last: 0, now: 0.46))
    }

    @Test
    func directionChangesDoNotBypassHeldStepCooldown() {
        // The same rule gates both invisible-touch and joystick updates.
        // Direction changes during a continuous hold cannot fire early.
        #expect(InvisibleTouchRules.canStep(
            last: nil, now: 10.0
        ))
        #expect(!InvisibleTouchRules.canStep(
            last: 10.0, now: 10.20
        ))
        #expect(!InvisibleTouchRules.canStep(
            last: 10.0, now: 10.44
        ))
        #expect(InvisibleTouchRules.canStep(
            last: 10.0, now: 10.46
        ))
    }

    @Test
    func newTouchStillGetsAnImmediateMovementStep() {
        // Ending a touch resets lastMovementAt; the next one can move
        // immediately rather than inheriting the preceding hold's delay.
        #expect(InvisibleTouchRules.canStep(
            last: nil, now: 20.0
        ))
        #expect(!InvisibleTouchRules.canStep(
            last: 20.0, now: 20.05
        ))
        #expect(InvisibleTouchRules.canStep(
            last: nil, now: 20.05
        ))
    }

    @Test
    func walkingTweenMatchesSlowerInputCadence() {
        #expect(abs(
            CharacterActor.movementDuration(for: .walk) - 0.35
        ) < 0.0001)
        #expect(CharacterActor.movementDuration(for: .walk)
            < InvisibleTouchRules.moveRepeatInterval)
        #expect(abs(
            CharacterActor.movementDuration(for: .jump) - 0.22
        ) < 0.0001)
        #expect(abs(
            CharacterActor.movementDuration(for: .fall) - 0.35
        ) < 0.0001)
        #expect(abs(
            CharacterActor.movementDuration(for: .grab) - 0.14
        ) < 0.0001)
        #expect(abs(
            CharacterActor.animationPlaybackSpeed(for: .walk) - Float(0.30 / 0.35)
        ) < 0.0001)
        #expect(CharacterActor.animationPlaybackSpeed(for: .jump) == 1)
    }

    @Test
    func fallingDurationUsesWalkingWorldSpeedForAnyDistance() {
        let step = BoardRenderer.blockSize + BoardRenderer.blockGap
        let oneBlock = CharacterActor.movementDuration(
            for: .fall, distance: step
        )
        let threeBlocks = CharacterActor.movementDuration(
            for: .fall, distance: step * 3
        )

        #expect(abs(oneBlock - 0.35) < 0.0001)
        #expect(abs(threeBlocks - 1.05) < 0.0001)
        #expect(abs(threeBlocks / oneBlock - 3) < 0.0001)
        #expect(abs(
            CharacterActor.movementDuration(for: .jump, distance: step * 3) - 0.22
        ) < 0.0001)
    }

    @Test
    func fallTransitionWalksToLedgeThenMovesOnlyVertically() {
        let level = Level(width: 5, height: 5)
        let before = PlayerState(
            column: 2, depth: 2, elevation: 3, facing: .right
        )
        let landing = PlayerState(
            column: 3, depth: 2, elevation: 0, facing: .right
        )
        let transition = CharacterMotion.fallTransition(
            before: before,
            after: landing
        )

        #expect(transition != nil)
        #expect(transition?.ledge.column == landing.column)
        #expect(transition?.ledge.depth == landing.depth)
        #expect(transition?.ledge.elevation == before.elevation)
        #expect(transition?.landing == landing)

        let start = BoardRenderer.playerPosition(for: before, in: level)
        let ledge = BoardRenderer.playerPosition(
            for: transition?.ledge ?? before,
            in: level
        )
        let end = BoardRenderer.playerPosition(for: landing, in: level)
        #expect(abs(start.y - ledge.y) < 0.0001)
        #expect(abs(ledge.x - end.x) < 0.0001)
        #expect(abs(ledge.z - end.z) < 0.0001)
        #expect(ledge.y > end.y)
    }

    @Test
    func fallWaypointsStayVerticalAtFrontSidesAndBack() {
        let before = PlayerState(
            column: 2, depth: 2, elevation: 2, facing: .up
        )
        let landings = [
            PlayerState(column: 2, depth: 1, elevation: 0, facing: .up),
            PlayerState(column: 2, depth: 3, elevation: 0, facing: .down),
            PlayerState(column: 1, depth: 2, elevation: 0, facing: .left),
            PlayerState(column: 3, depth: 2, elevation: 0, facing: .right)
        ]

        for landing in landings {
            let transition = CharacterMotion.fallTransition(
                before: before,
                after: landing
            )
            #expect(transition?.ledge.column == landing.column)
            #expect(transition?.ledge.depth == landing.depth)
            #expect(transition?.ledge.elevation == before.elevation)
        }
    }

    @Test
    func directionalInputsAreBlockedUntilFallLandingCompletes() {
        let before = PlayerState(
            column: 2, depth: 2, elevation: 2, facing: .right
        )
        let landing = PlayerState(
            column: 3, depth: 2, elevation: 0, facing: .right
        )
        let transition = CharacterMotion.fallTransition(
            before: before,
            after: landing
        )

        // Every control scheme reaches this same gate, including repeated
        // direction and direction-reversal events from held controls.
        #expect(!CharacterMotion.acceptsInput(during: transition))
        #expect(!CharacterMotion.acceptsInput(during: transition))
        #expect(CharacterMotion.acceptsInput(during: nil))
    }

    @Test
    func levelMovementStillResolvesTheSameFinalLandingState() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)
        let before = game.player
        game.handle(.move(.right))

        let transition = CharacterMotion.fallTransition(
            before: before,
            after: game.player
        )
        #expect(transition != nil)
        #expect(transition?.landing == game.player)
        #expect(game.player.elevation < before.elevation)
        #expect(CharacterMotion.restingPose(
            isGrabbing: game.isGrabbing,
            isComplete: game.isComplete
        ) == .idle)
    }

    @Test
    func sparkleAppearsAtThePlayerTouchedBlockNotTheGroupCenter() {
        let level = Level(width: 5, height: 3)
        let region = BlockVisualRegion(
            cells: [
                GridCellPosition(x: 1, y: 1),
                GridCellPosition(x: 4, y: 1)
            ],
            colorIndex: 2,
            pullDepth: 2
        )
        let contact = BlockSparkleContact(
            cell: GridCellPosition(x: 4, y: 1),
            facing: .up,
            playerDepth: 3
        )

        let point = GroupRenderer.sparkleContactPoint(
            for: contact, in: region, level: level
        )
        let expected = BoardRenderer.blockCenter(
            x: 4, y: 1, in: level
        )

        #expect(point != nil)
        #expect(abs((point?.x ?? 0) - expected.x) < 0.0001)
        #expect(abs((point?.y ?? 0) - expected.y) < 0.0001)
        #expect((point?.x ?? 0) > BoardRenderer.blockSize)
        #expect(abs(
            (point?.z ?? 0) - GroupRenderer.sparkleFrontOffset(for: 2)
        ) < 0.0001)
    }

    @Test
    func sparkleUsesTheExposedSideWhenPlayerGrabsFromTheSide() {
        let level = Level(width: 5, height: 3)
        let cell = GridCellPosition(x: 1, y: 1)
        let region = BlockVisualRegion(
            cells: [cell], colorIndex: 2, pullDepth: 2
        )
        let center = BoardRenderer.blockCenter(x: 1, y: 1, in: level)

        let fromRight = GroupRenderer.sparkleContactPoint(
            for: BlockSparkleContact(
                cell: cell, facing: .left, playerDepth: 2
            ),
            in: region, level: level
        )
        let fromLeft = GroupRenderer.sparkleContactPoint(
            for: BlockSparkleContact(
                cell: cell, facing: .right, playerDepth: 2
            ),
            in: region, level: level
        )

        #expect((fromRight?.x ?? 0) > center.x)
        #expect((fromLeft?.x ?? 0) < center.x)
        #expect(abs((fromRight?.y ?? 0) - center.y) < 0.0001)
        #expect((fromRight?.z ?? 0) <= GroupRenderer.blockLength(for: 2) / 2)
    }

    @Test
    func sparkleRequiresTheActualTouchedCellAndFacing() {
        let level = Level(width: 5, height: 3)
        let region = BlockVisualRegion(
            cells: [GridCellPosition(x: 1, y: 1)],
            colorIndex: 2, pullDepth: 1
        )
        let wrongCell = BlockSparkleContact(
            cell: GridCellPosition(x: 4, y: 1),
            facing: .up,
            playerDepth: 2
        )
        let wrongFace = BlockSparkleContact(
            cell: GridCellPosition(x: 1, y: 1),
            facing: .down,
            playerDepth: 2
        )

        #expect(GroupRenderer.sparkleContactPoint(
            for: wrongCell, in: region, level: level
        ) == nil)
        #expect(GroupRenderer.sparkleContactPoint(
            for: wrongFace, in: region, level: level
        ) == nil)
    }

    @Test
    func sparkleOnlyOccursAfterARealPushOrPull() {
        #expect(BlockSparkleContact.shouldEmit(
            for: .push,
            wasGrabbing: false,
            changedBlockDepth: true
        ))
        #expect(BlockSparkleContact.shouldEmit(
            for: .move(.down),
            wasGrabbing: true,
            changedBlockDepth: true
        ))
        #expect(!BlockSparkleContact.shouldEmit(
            for: .move(.left),
            wasGrabbing: true,
            changedBlockDepth: true
        ))
        #expect(!BlockSparkleContact.shouldEmit(
            for: .move(.up),
            wasGrabbing: false,
            changedBlockDepth: true
        ))
        #expect(!BlockSparkleContact.shouldEmit(
            for: .pull,
            wasGrabbing: true,
            changedBlockDepth: false
        ))
        #expect(!BlockSparkleContact.shouldEmit(
            for: .undo,
            wasGrabbing: false,
            changedBlockDepth: true
        ))
    }

    @Test
    func fullDepthOutlineAddsFourCornerRailsToOneBlock() {
        let level = Level(width: 5, height: 3)
        let region = BlockVisualRegion(
            cells: [GridCellPosition(x: 1, y: 1)],
            colorIndex: 2, pullDepth: 2
        )
        let vertices = GroupRenderer.outlineBoundaryVertices(
            for: region
        )

        #expect(vertices.count == 4)
        #expect(vertices.contains(GridCellPosition(x: 1, y: 1)))
        #expect(vertices.contains(GridCellPosition(x: 3, y: 3)))
        #expect(GroupRenderer.blockLength(for: 2)
            > GroupRenderer.blockLength(for: 0))

        var renderLevel = level
        renderLevel.setCell(
            x: 1, y: 1, cell: .block(colorIndex: 2, pullDepth: 2)
        )
        let shapeLayer = GroupRenderer.makeLayer(from: renderLevel)
        let outline = shapeLayer.findEntity(named: "Outline")
        #expect(outline != nil)
        let frontCount = outline?.children.filter {
            $0.name == "FrontEdge"
        }.count ?? 0
        let rearCount = outline?.children.filter {
            $0.name == "BackEdge"
        }.count ?? 0
        let railCount = outline?.children.filter {
            $0.name == "DepthRail"
        }.count ?? 0

        #expect(frontCount == 4)
        #expect(rearCount == 4)
        #expect(railCount == 4)
    }

    @Test
    func connectedBlocksShareOnlyAnExteriorDepthOutline() {
        let region = BlockVisualRegion(
            cells: [
                GridCellPosition(x: 1, y: 1),
                GridCellPosition(x: 2, y: 1)
            ],
            colorIndex: 3,
            pullDepth: 3
        )
        let corners = GroupRenderer.outlineBoundaryVertices(for: region)

        #expect(corners.count == 4)
        #expect(!corners.contains(GridCellPosition(x: 3, y: 1)))
        #expect(!corners.contains(GridCellPosition(x: 3, y: 3)))
        #expect(corners.contains(GridCellPosition(x: 1, y: 1)))
        #expect(corners.contains(GridCellPosition(x: 5, y: 3)))
    }

    @Test
    func stackedCellsDoNotCreateDepthRailsAcrossSideFaces() {
        var level = Level(width: 4, height: 4)
        level.setCell(
            x: 1, y: 1,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )
        level.setCell(
            x: 1, y: 2,
            cell: .block(colorIndex: 2, pullDepth: 2)
        )
        let shapes = GroupRenderer.makeLayer(from: level)
        let outline = shapes.findEntity(named: "Outline")
        let rails = outline?.children.filter {
            $0.name == "DepthRail"
        } ?? []

        #expect(rails.count == 4)
    }

    @Test
    func concaveCornersStillReceiveFullDepthRails() {
        let region = BlockVisualRegion(
            cells: [
                GridCellPosition(x: 1, y: 1),
                GridCellPosition(x: 2, y: 1),
                GridCellPosition(x: 1, y: 2)
            ],
            colorIndex: 2,
            pullDepth: 2
        )
        let corners = GroupRenderer.outlineBoundaryVertices(for: region)

        #expect(corners.count == 6)
        #expect(corners.contains(GridCellPosition(x: 3, y: 3)))
        #expect(!corners.contains(GridCellPosition(x: 3, y: 1)))
        #expect(!corners.contains(GridCellPosition(x: 1, y: 3)))
    }

    // MARK: - Checkpoint 32: manholes and ladders

    private func makeManholeGame(
        destinationCovered: Bool = false,
        includePartner: Bool = true,
        supportDepth: UInt8 = 2
    ) -> GameState {
        var level = Level(width: 5, height: 4)
        level.setCell(
            x: 1, y: 3,
            cell: .block(colorIndex: 1, pullDepth: supportDepth)
        )
        level.setCell(
            x: 3, y: 1,
            cell: .block(colorIndex: 2, pullDepth: supportDepth)
        )
        let source = Manhole(column: 1, row: 3, colorIndex: 1)
        level.manholes = [source]
        if includePartner {
            level.manholes.append(Manhole(column: 3, row: 1, colorIndex: 1))
        }
        if destinationCovered {
            level.setCell(
                x: 3, y: 0,
                cell: .block(colorIndex: 0, pullDepth: supportDepth)
            )
        }
        return GameState(
            level: level,
            start: PlayerState(
                column: 1,
                depth: Int(supportDepth),
                elevation: 1,
                facing: .up
            )
        )
    }

    private func solveDevelopmentManholeLevel(_ game: GameState) {
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.move(.right))
        game.handle(.move(.right))
        game.handle(.move(.right))
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.move(.left))
        game.handle(.move(.left))
        game.handle(.move(.left))
        game.handle(.move(.down))
        game.handle(.move(.up))
        game.handle(.jump)
        game.handle(.jump)
        game.handle(.move(.right))
    }

    @Test
    func manholesTraverseBidirectionallyByJumping() {
        let game = makeManholeGame()
        game.handle(.jump)
        #expect(game.player == PlayerState(
            column: 3, depth: 2, elevation: 3, facing: .up
        ))
        #expect(game.lastManholeTraversal != nil)
        game.handle(.jump)
        #expect(game.player.column == 1)
        #expect(game.player.elevation == 1)
    }

    @Test
    func differentlyColoredPairsDoNotCrossConnect() {
        let game = makeManholeGame()
        var level = game.level
        level.setCell(x: 0, y: 2, cell: .block(colorIndex: 3, pullDepth: 1))
        level.setCell(x: 4, y: 2, cell: .block(colorIndex: 4, pullDepth: 1))
        level.manholes += [
            Manhole(column: 0, row: 2, colorIndex: 2),
            Manhole(column: 4, row: 2, colorIndex: 2)
        ]
        let multi = GameState(level: level, start: game.player)
        multi.handle(.jump)
        #expect(multi.player.column == 3)
        #expect(multi.level.manholes.count == 4)
    }

    @Test
    func coveredDestinationKeepsBothLidsUnavailable() {
        let game = makeManholeGame(destinationCovered: true)
        let before = game.player
        game.handle(.jump)
        #expect(game.player == before)
        #expect(game.lastManholeTraversal == nil)
        #expect(game.statusText.contains("blocked"))
    }

    @Test
    func missingAndAmbiguousPairsFailSafely() {
        let missing = makeManholeGame(includePartner: false)
        missing.handle(.jump)
        #expect(missing.player.column == 1)

        let ambiguous = makeManholeGame()
        ambiguous.level.manholes.append(
            Manhole(column: 3, row: 1, colorIndex: 1)
        )
        ambiguous.handle(.jump)
        #expect(ambiguous.player.column == 1)
    }

    @Test
    func manholePositionsFollowSupportingBlockDepth() {
        let game = makeManholeGame()
        let source = game.level.manholes[0]
        let first = game.playerPosition(at: source)
        guard var block = game.level.cell(x: 1, y: 3) else {
            Issue.record("Expected the manhole support block")
            return
        }
        block.pullDepth = 3
        game.level.setCell(x: 1, y: 3, cell: block)
        let moved = game.playerPosition(at: source)
        #expect(first?.depth == 2)
        #expect(moved?.depth == 3)
        #expect(ManholeRenderer.position(for: source, in: game.level)?.z
            == BoardRenderer.depthStep * 3)
    }

    @Test
    func traversalIsOneMoveAndCanBeUndoneAndReset() {
        let game = makeManholeGame()
        let start = game.player
        game.handle(.jump)
        #expect(game.moveCount == 1)
        game.handle(.undo)
        #expect(game.player == start)
        #expect(game.moveCount == 0)
        #expect(game.lastManholeTraversal?.start.column == 3)
        #expect(game.lastManholeTraversal?.end == start)
        game.handle(.jump)
        game.handle(.reset)
        #expect(game.player == start)
        #expect(game.moveCount == 0)
    }

    @Test
    func activeTraversalRejectsPresentationInput() {
        let game = makeManholeGame()
        game.handle(.jump)
        #expect(!CharacterMotion.acceptsManholeInput(
            during: game.lastManholeTraversal
        ))
        #expect(CharacterMotion.acceptsManholeInput(
            during: Optional<ManholeTraversal>.none
        ))
    }

    @Test
    func nativeLevelRoundTripPreservesManholes() throws {
        let game = makeManholeGame()
        var level = game.level
        level.setCell(x: 4, y: 0, cell: .block(colorIndex: 4))
        let saved = SavedCustomLevel(
            id: UUID(), name: "Manholes", level: level,
            goalColumn: 4, savedAt: Date()
        )
        let decoded = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        #expect(decoded.level.manholes == saved.level.manholes)
    }

    @Test
    func qrRoundTripPreservesManholesAndLegacyLevels() throws {
        var level = Level(width: 3, height: 2)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 2))
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 4))
        level.manholes = [
            Manhole(column: 0, row: 1, colorIndex: 1),
            Manhole(column: 1, row: 1, colorIndex: 1)
        ]
        let saved = SavedCustomLevel(
            id: UUID(), name: "QR Manholes", level: level,
            goalColumn: 2, savedAt: Date()
        )
        let decoded = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        #expect(decoded.level.manholes.count == 2)

        var legacyLevel = level
        legacyLevel.manholes = []
        let legacy = SavedCustomLevel(
            id: UUID(), name: "Legacy", level: legacyLevel,
            goalColumn: 2, savedAt: Date()
        )
        #expect(try LevelShareCodec.decode(
            LevelShareCodec.encode(legacy)
        ).level.manholes.isEmpty)
    }

    @Test
    func levelsWithoutManholesKeepNormalJumpBehavior() {
        let game = GameState()
        let before = game.player
        game.handle(.jump)
        #expect(game.lastManholeTraversal == nil)
        #expect(game.player == before || game.player.elevation > before.elevation)
    }

    @Test
    func retractedManholesAreMarkedButCannotBeEntered() {
        let game = makeManholeGame(supportDepth: 0)
        let source = game.level.manholes[0]
        #expect(!game.isManholeExposed(source))
        let before = game.player
        game.handle(.jump)
        #expect(game.player == before)

        let layer = ManholeRenderer.makeLayer(from: game.level)
        #expect(layer.findEntity(named: BlockMechanicIndicator.rootName) != nil)
        #expect(layer.findEntity(named: BlockMechanicIndicator.symbolName) != nil)
    }

    @Test
    func extendingBothSupportsEnablesTraversalAndRetractionDisablesIt() {
        let game = makeManholeGame(supportDepth: 0)
        let source = game.level.manholes[0]
        let destination = game.level.manholes[1]
        for manhole in [source, destination] {
            guard var cell = game.level.cell(
                x: manhole.column, y: manhole.row
            ) else {
                Issue.record("Missing manhole support")
                return
            }
            cell.pullDepth = 1
            game.level.setCell(x: manhole.column, y: manhole.row, cell: cell)
        }
        #expect(game.isManholeExposed(source))
        #expect(game.isManholeExposed(destination))

        game.player = PlayerState(
            column: 1, depth: 1, elevation: 1, facing: .up
        )
        game.handle(.jump)
        #expect(game.player.column == 3)

        guard var destinationCell = game.level.cell(x: 3, y: 1) else {
            Issue.record("Missing destination support")
            return
        }
        destinationCell.pullDepth = 0
        game.level.setCell(x: 3, y: 1, cell: destinationCell)
        #expect(!game.isManholeExposed(destination))
    }

    @Test
    func developmentLevelsStartRetractedAndResetTheirDepths() {
        for id in 32...36 {
            let game = LevelCatalog.makeGame(for: id)
            #expect(game.level.cells.allSatisfy { $0.pullDepth == 0 })
            game.handle(.move(.up))
            game.handle(.pull)
            #expect(game.level.cells.contains { $0.pullDepth > 0 })
            game.handle(.reset)
            #expect(game.level.cells.allSatisfy { $0.pullDepth == 0 })
        }
    }

    @Test
    func developmentFlagsAttachToTheirGoalBlocks() {
        for id in 32...36 {
            let game = LevelCatalog.makeGame(for: id)
            let support = game.goal?.flagBlockCell(in: game.level)
            #expect(support == GridCellPosition(x: 5, y: 2))
            #expect(game.goal.flatMap {
                GoalFlag.facePosition(for: $0, in: game.level)
            } != nil)
        }
    }

    @Test
    func everyDevelopmentManholeLevelCanReachItsFlag() {
        for id in 32...36 {
            let game = LevelCatalog.makeGame(for: id)
            solveDevelopmentManholeLevel(game)
            #expect(game.isComplete, "Development level \(id) was not solved")
            #expect(game.player == PlayerState(
                column: 5, depth: 1, elevation: 3, facing: .right
            ))
        }
    }

    @Test
    func mechanicIndicatorTracksTheSupportingFrontFace() {
        let level = makeManholeGame().level
        let source = level.manholes[0]
        let depth = level.cell(x: source.column, y: source.row)?.pullDepth ?? 0
        let position = BlockMechanicIndicator.frontPosition(
            column: source.column,
            row: source.row,
            pullDepth: depth,
            in: level
        )
        #expect(position.z == BoardRenderer.frontZ(for: depth) + 0.006)
    }

    private func makePulloutSwitchGame(
        supportColor: UInt8 = 0,
        targetColor: UInt8 = 1,
        obstructPlayer: Bool = false,
        includeSecondGroup: Bool = false
    ) -> GameState {
        var level = Level(width: 5, height: 3)
        level.setCell(
            x: 1, y: 2,
            cell: .block(colorIndex: supportColor, pullDepth: 1)
        )
        level.setCell(
            x: 3, y: 2,
            cell: .block(colorIndex: targetColor)
        )
        if includeSecondGroup {
            level.setCell(
                x: 4, y: 1,
                cell: .block(colorIndex: targetColor, pullDepth: 2)
            )
        }
        if obstructPlayer {
            level.setCell(
                x: 1, y: 1,
                cell: .block(colorIndex: targetColor)
            )
        }
        level.pulloutSwitches = [
            PulloutSwitch(column: 1, row: 2, colorIndex: targetColor)
        ]
        return GameState(
            level: level,
            start: PlayerState(
                column: 1, depth: 2, elevation: 0, facing: .up
            )
        )
    }

    @Test
    func pulloutSwitchFullyExtendsMatchingColor() {
        let game = makePulloutSwitchGame()
        game.handle(.jump)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 3)
        #expect(game.lastPulloutSwitchActivation?.affectedCells == [
            GridCellPosition(x: 3, y: 2)
        ])
        #expect(game.moveCount == 1)
    }

    @Test
    func pulloutSwitchIgnoresOtherColorsAndMovesSeparateGroups() {
        let game = makePulloutSwitchGame(includeSecondGroup: true)
        game.level.setCell(x: 2, y: 2, cell: .block(colorIndex: 2))
        game.handle(.jump)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 3)
        #expect(game.level.cell(x: 4, y: 1)?.pullDepth == 3)
        #expect(game.level.cell(x: 2, y: 2)?.pullDepth == 0)
        #expect(game.lastPulloutSwitchActivation?.affectedCells.count == 2)
    }

    @Test
    func multipleSwitchesActivateOnlyTheirOwnColors() {
        var level = Level(width: 5, height: 3)
        level.setCell(x: 0, y: 2, cell: .block(colorIndex: 0, pullDepth: 1))
        level.setCell(x: 1, y: 2, cell: .block(colorIndex: 0, pullDepth: 1))
        level.setCell(x: 3, y: 2, cell: .block(colorIndex: 1))
        level.setCell(x: 4, y: 2, cell: .block(colorIndex: 2))
        level.pulloutSwitches = [
            PulloutSwitch(column: 0, row: 2, colorIndex: 1),
            PulloutSwitch(column: 1, row: 2, colorIndex: 2)
        ]
        let game = GameState(
            level: level,
            start: PlayerState(column: 0, depth: 2, elevation: 0, facing: .up)
        )
        game.handle(.jump)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 3)
        #expect(game.level.cell(x: 4, y: 2)?.pullDepth == 0)
        game.handle(.move(.right))
        #expect(game.level.cell(x: 4, y: 2)?.pullDepth == 3)
    }

    @Test
    func retractedAndCoveredPulloutSwitchesDoNotActivate() {
        let retracted = makePulloutSwitchGame()
        retracted.level.setCell(x: 1, y: 2, cell: .block(colorIndex: 0))
        let gadget = retracted.level.pulloutSwitches[0]
        #expect(!retracted.isPulloutSwitchExposed(gadget))

        let covered = makePulloutSwitchGame()
        covered.level.setCell(x: 1, y: 1, cell: .block(colorIndex: 0, pullDepth: 1))
        #expect(!covered.isPulloutSwitchExposed(covered.level.pulloutSwitches[0]))
        covered.handle(.jump)
        #expect(covered.level.cell(x: 3, y: 2)?.pullDepth == 0)
    }

    @Test
    func switchRejectsExtensionThatWouldClipCharacter() {
        let game = makePulloutSwitchGame(obstructPlayer: true)
        game.handle(.jump)
        #expect(game.level.cell(x: 1, y: 1)?.pullDepth == 0)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 0)
        #expect(game.lastPulloutSwitchActivation == nil)
        #expect(game.statusText.contains("safely"))
    }

    @Test
    func characterRidesMatchingSwitchSupportToMaximumDepth() {
        let game = makePulloutSwitchGame(supportColor: 1)
        game.handle(.jump)
        #expect(game.level.cell(x: 1, y: 2)?.pullDepth == 3)
        #expect(game.player.depth == 3)
        #expect(game.player.elevation == 1)
    }

    @Test
    func repeatedActivationDoesNotExceedMaximumDepth() {
        let game = makePulloutSwitchGame()
        game.handle(.jump)
        game.handle(.move(.down))
        game.handle(.move(.up))
        game.handle(.jump)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 3)
        #expect(game.lastPulloutSwitchActivation == nil)
    }

    @Test
    func pulloutSwitchActivationCanBeUndoneAndReset() {
        let game = makePulloutSwitchGame()
        game.handle(.jump)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 3)
        game.handle(.undo)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 0)
        #expect(game.lastPulloutSwitchActivation != nil)
        game.handle(.jump)
        game.handle(.reset)
        #expect(game.level.cell(x: 3, y: 2)?.pullDepth == 0)
        #expect(game.moveCount == 0)
    }

    @Test
    func switchPresentationRejectsInputUntilItFinishes() {
        let game = makePulloutSwitchGame()
        game.handle(.jump)
        #expect(!CharacterMotion.acceptsPulloutSwitchInput(
            during: game.lastPulloutSwitchActivation
        ))
        #expect(CharacterMotion.acceptsPulloutSwitchInput(during: nil))
    }

    @Test
    func switchIndicatorAndModelTrackSupportingDepth() {
        let game = makePulloutSwitchGame()
        let gadget = game.level.pulloutSwitches[0]
        let modelPosition = PulloutSwitchRenderer.position(for: gadget, in: game.level)
        let badgePosition = BlockMechanicIndicator.frontPosition(
            column: gadget.column,
            row: gadget.row,
            pullDepth: 1,
            in: game.level
        )
        #expect(modelPosition?.z == BoardRenderer.depthStep)
        #expect(badgePosition.z == BoardRenderer.frontZ(for: 1) + 0.006)
    }

    @Test
    func nativeAndQRRoundTripsPreserveBothGadgetTypes() throws {
        var level = Level(width: 4, height: 2)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 0))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 4))
        level.manholes = [
            Manhole(column: 1, row: 1, colorIndex: 2),
            Manhole(column: 2, row: 1, colorIndex: 2)
        ]
        level.pulloutSwitches = [
            PulloutSwitch(column: 0, row: 1, colorIndex: 1)
        ]
        let saved = SavedCustomLevel(
            id: UUID(), name: "Both Gadgets", level: level,
            goalColumn: 3, savedAt: Date()
        )
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        #expect(native.level.manholes.count == 2)
        #expect(native.level.pulloutSwitches.count == 1)
        let qr = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        #expect(qr.level.manholes.count == 2)
        #expect(qr.level.pulloutSwitches.count == 1)
    }

    @Test
    func codecsRejectMalformedPulloutSwitches() {
        var level = Level(width: 3, height: 2)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 4))
        level.pulloutSwitches = [
            PulloutSwitch(column: 8, row: 1, colorIndex: 3)
        ]
        let saved = SavedCustomLevel(
            id: UUID(), name: "Invalid Switch", level: level,
            goalColumn: 2, savedAt: Date()
        )
        #expect(throws: LevelFileError.invalidLevel) {
            _ = try LevelFileCodec.encode(saved)
        }
        #expect(throws: LevelShareError.invalidLevel) {
            _ = try LevelShareCodec.encode(saved)
        }
    }

    @Test
    func switchDevelopmentLevelsStartRetractedWithAttachedFlags() {
        for id in 37...41 {
            let game = LevelCatalog.makeGame(for: id)
            #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
            #expect(!game.level.pulloutSwitches.isEmpty)
            #expect(game.goal?.flagBlockCell(in: game.level) != nil)
        }
    }

    private func solveDevelopmentSwitchLevel(_ game: GameState, id: Int) {
        func action(_ value: PlayerAction) {
            game.handle(value)
        }
        action(.move(.up))
        action(.pull)
        action(.jump)
        if id == 38 {
            game.handle(.move(.right))
        }

        if id == 40 {
            action(.move(.down))
        } else {
            action(.move(.down))
            action(.move(.down))
            action(.move(.down))
        }

        if id == 41 {
            action(.move(.right))
            game.handle(.move(.right))
            game.handle(.move(.up))
            game.handle(.jump)
            game.handle(.jump)
            game.handle(.move(.right))
            return
        }

        let rightSteps = id == 38 ? 2 : 3
        for _ in 0..<rightSteps {
            game.handle(.move(.right))
        }
        action(.move(.up))
        action(.jump)
        action(.move(.right))
    }

    @Test
    func everyDevelopmentSwitchLevelCanReachItsFlag() {
        for id in 37...41 {
            let game = LevelCatalog.makeGame(for: id)
            solveDevelopmentSwitchLevel(game, id: id)
            #expect(game.isComplete, "Development level \(id) was not solved")
        }
    }

    // MARK: - Checkpoint 34: reset switches

    private func makeResetSwitchGame() -> GameState {
        var level = Level(width: 5, height: 2)
        level.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 1, pullDepth: 3, groupID: 7)
        )
        level.setCell(
            x: 3, y: 1,
            cell: .block(colorIndex: 1, pullDepth: 3, groupID: 7)
        )
        level.setCell(
            x: 4, y: 0,
            cell: .block(colorIndex: 4, pullDepth: 2)
        )
        level.resetSwitches = [ResetSwitch(column: 2, depth: 4)]
        return GameState(
            level: level,
            start: PlayerState(column: 1, depth: 4, elevation: 0, facing: .right),
            goal: LevelGoal(column: 4, depth: 1, elevation: 2)
        )
    }

    @Test
    func jumpingOntoResetSwitchRetractsEveryBlock() {
        let game = makeResetSwitchGame()
        game.handle(.jump)
        #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
        #expect(game.player == PlayerState(
            column: 2, depth: 4, elevation: 0, facing: .right
        ))
        #expect(game.moveCount == 1)
        #expect(game.lastResetSwitchActivation?.affectedCells.count == 3)
    }

    @Test
    func resetSwitchRequiresAJumpAndGroundPosition() {
        let walking = makeResetSwitchGame()
        walking.handle(.move(.right))
        #expect(walking.level.cells.contains { $0.pullDepth > 0 })
        #expect(walking.lastResetSwitchActivation == nil)

        let elevated = makeResetSwitchGame()
        elevated.player.elevation = 1
        elevated.handle(.jump)
        #expect(elevated.level.cells.contains { $0.pullDepth > 0 })
        #expect(elevated.lastResetSwitchActivation == nil)
    }

    @Test
    func resetSwitchHandlesRepeatedActivationSafely() {
        let game = makeResetSwitchGame()
        game.level.resetSwitches.append(ResetSwitch(column: 0, depth: 4))
        game.handle(.jump)
        game.handle(.move(.left))
        game.handle(.jump)
        #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
        #expect(game.lastResetSwitchActivation?.affectedCells.isEmpty == true)
        #expect(game.player.column == 0)
    }

    @Test
    func undoRestoresResetBlocksPlayerAndMoveCount() {
        let game = makeResetSwitchGame()
        let before = game.level
        let player = game.player
        game.handle(.jump)
        #expect(game.canUndo)
        game.handle(.undo)
        #expect(game.level == before)
        #expect(game.player == player)
        #expect(game.moveCount == 0)
        #expect(game.lastResetSwitchActivation?.end == player)
    }

    @Test
    func resetButtonStillRestoresAuthoredDepthAndClearsHistory() {
        let game = makeResetSwitchGame()
        game.handle(.jump)
        #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
        game.handle(.reset)
        #expect(game.level.cells.filter(\.isOccupied).map(\.pullDepth).sorted() == [2, 3, 3])
        #expect(game.player.column == 1)
        #expect(game.moveCount == 0)
        #expect(!game.canUndo)
    }

    @Test
    func resetSwitchClosesManholesAndClearsPulloutResults() {
        let game = makeResetSwitchGame()
        let source = Manhole(column: 2, row: 1, colorIndex: 2)
        let destination = Manhole(column: 3, row: 1, colorIndex: 2)
        game.level.manholes = [source, destination]
        game.level.pulloutSwitches = [
            PulloutSwitch(column: 4, row: 0, colorIndex: 1)
        ]
        #expect(game.isManholeExposed(source))
        game.handle(.jump)
        #expect(!game.isManholeExposed(source))
        #expect(!game.isManholeExposed(destination))
        #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
    }

    @Test
    func resetPresentationProtectsInputAndHasStablePosition() {
        let game = makeResetSwitchGame()
        let resetSwitch = game.level.resetSwitches[0]
        let position = ResetSwitchRenderer.position(for: resetSwitch, in: game.level)
        #expect(position.x.isFinite && position.y.isFinite && position.z.isFinite)
        let activation = ResetSwitchActivation(
            resetSwitch: resetSwitch,
            affectedCells: [],
            start: game.player,
            end: game.player
        )
        #expect(!CharacterMotion.acceptsResetSwitchInput(during: activation))
        #expect(CharacterMotion.acceptsResetSwitchInput(during: nil))
    }

    @Test
    func nativeAndQRRoundTripsPreserveAllThreeGadgets() throws {
        var level = Level(width: 4, height: 2)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 0))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 4))
        level.manholes = [
            Manhole(column: 1, row: 1, colorIndex: 2),
            Manhole(column: 2, row: 1, colorIndex: 2)
        ]
        level.pulloutSwitches = [PulloutSwitch(column: 0, row: 1, colorIndex: 1)]
        level.resetSwitches = [ResetSwitch(column: 3, depth: 4)]
        let saved = SavedCustomLevel(
            id: UUID(), name: "All Gadgets", level: level,
            goalColumn: 3, savedAt: Date()
        )
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        let qr = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        #expect(native.level.resetSwitches.map { [$0.column, $0.depth] } == [[3, 4]])
        #expect(qr.level.manholes.count == 2)
        #expect(qr.level.pulloutSwitches.count == 1)
        #expect(qr.level.resetSwitches.map { [$0.column, $0.depth] } == [[3, 4]])
    }

    @Test
    func codecsRejectMalformedResetSwitches() {
        var level = Level(width: 3, height: 2)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 4))
        level.resetSwitches = [ResetSwitch(column: 8, depth: 0)]
        let saved = SavedCustomLevel(
            id: UUID(), name: "Invalid Reset", level: level,
            goalColumn: 2, savedAt: Date()
        )
        #expect(throws: LevelFileError.invalidLevel) {
            _ = try LevelFileCodec.encode(saved)
        }
        #expect(throws: LevelShareError.invalidLevel) {
            _ = try LevelShareCodec.encode(saved)
        }
    }

    @Test
    func legacyLevelJSONDefaultsToNoResetSwitches() throws {
        let data = """
        {"width":1,"height":1,"cells":[{"isOccupied":true,"colorIndex":0,"pullDepth":0,"groupID":0}]}
        """.data(using: .utf8)!
        let level = try JSONDecoder().decode(Level.self, from: data)
        #expect(level.resetSwitches.isEmpty)
    }

    @Test
    func resetDevelopmentLevelsStartRetractedWithAttachedFlags() {
        for id in 42...46 {
            let game = LevelCatalog.makeGame(for: id)
            #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
            #expect(game.level.resetSwitches.count == 1)
            #expect(game.goal?.flagBlockCell(in: game.level) != nil)
        }
    }

    private func solveDevelopmentResetLevel(_ game: GameState, id: Int) {
        // Build once, deliberately reset from the front floor switch, rebuild,
        // then finish using the corresponding Checkpoint 33 route.
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)
        game.handle(.move(.down))
        game.handle(.move(.down))
        game.handle(.move(.down))
        game.handle(.jump)

        for _ in 0..<4 { game.handle(.move(.up)) }
        game.handle(.pull)
        game.handle(.jump)
        if id == 44 { game.handle(.move(.right)) }
        game.handle(.move(.down))
        game.handle(.move(.down))
        game.handle(.move(.down))

        if id >= 45 {
            game.handle(.move(.right))
            game.handle(.move(.right))
            game.handle(.move(.up))
            game.handle(.jump)
            game.handle(.jump)
            game.handle(.move(.right))
        } else {
            let rightSteps = id == 44 ? 2 : 3
            for _ in 0..<rightSteps { game.handle(.move(.right)) }
            game.handle(.move(.up))
            game.handle(.jump)
            game.handle(.move(.right))
        }
    }

    @Test
    func everyDevelopmentResetLevelUsesResetAndReachesFlag() {
        for id in 42...46 {
            let game = LevelCatalog.makeGame(for: id)
            solveDevelopmentResetLevel(game, id: id)
            #expect(game.isComplete, "Development level \(id) was not solved")
        }
    }

    // MARK: - Checkpoint 34.1: action-based rewind

    @Test
    func walkingEventRestoresExactSnapshotAndReverseOrder() {
        let game = GameState()
        let before = game.player
        game.handle(.move(.left))
        let after = game.player
        let event = game.latestActionEvent
        #expect(event?.kind == .walk(.left))
        #expect(event?.forwardWaypoints.map(\.player) == [before, after])
        #expect(event?.reverseWaypoints.map(\.player) == [after, before])

        let transaction = game.rewindOne()
        #expect(transaction?.event == event)
        #expect(game.player == before)
        #expect(game.moveCount == 0)
        #expect(game.historyCount == 0)
    }

    @Test
    func turningAndGrabEventsRestoreFacingAndContact() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.grab)
        let target = game.grabbedTarget
        #expect(game.latestActionEvent?.kind == .grab)
        #expect(game.latestActionEvent?.afterGrabbedTarget == target)
        #expect(game.moveCount == 1)

        game.handle(.releaseGrab)
        #expect(game.latestActionEvent?.kind == .releaseGrab)
        _ = game.rewindOne()
        #expect(game.grabbedTarget == target)
        #expect(game.isGrabbing)
        _ = game.rewindOne()
        #expect(!game.isGrabbing)
        #expect(game.player.facing == .up)
    }

    @Test
    func jumpEventRecordsApexAndReverseArc() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.pull)
        let launch = game.player
        game.handle(.jump)
        guard let event = game.latestActionEvent else {
            Issue.record("Missing jump event")
            return
        }
        #expect(event.kind == .jump)
        #expect(event.forwardWaypoints.count == 3)
        #expect(event.forwardWaypoints[0].player == launch)
        #expect(event.forwardWaypoints[1].verticalOffset > 0)
        #expect(event.reverseWaypoints.last?.player == launch)
    }

    @Test
    func fallEventReversesVerticalSegmentBeforeStepOff() {
        let game = GameState()
        game.handle(.move(.up))
        game.handle(.pull)
        game.handle(.jump)
        let ledge = game.player
        game.handle(.move(.right))
        guard let event = game.latestActionEvent else {
            Issue.record("Missing fall event")
            return
        }
        #expect(event.kind == .fall(.right))
        #expect(event.forwardWaypoints.count == 3)
        #expect(event.forwardWaypoints[1].player.elevation == ledge.elevation)
        #expect(event.forwardWaypoints[2].player.elevation < ledge.elevation)
        #expect(event.reverseWaypoints[1].player.elevation == ledge.elevation)
        #expect(event.reverseWaypoints[2].player == ledge)
    }

    @Test
    func blockEventRecordsEveryConnectedDepthAndContactMotion() {
        let game = GameState()
        game.handle(.move(.left))
        game.handle(.move(.up))
        game.handle(.grab)
        let playerBefore = game.player
        game.handle(.move(.down))
        guard let event = game.latestActionEvent else {
            Issue.record("Missing pull event")
            return
        }
        #expect(event.kind == .pull)
        #expect(event.blockChanges.count == 2)
        #expect(event.movesSimultaneouslyWithBlocks)
        #expect(event.beforePlayer == playerBefore)
        _ = game.rewindOne()
        #expect(game.player == playerBefore)
        #expect(game.isGrabbing)
        #expect(game.level.cell(x: 1, y: 4)?.pullDepth == 0)
        #expect(game.level.cell(x: 2, y: 4)?.pullDepth == 0)
    }

    @Test
    func manholeRewindUsesPortalMetadataWithoutBoardInterpolation() {
        let game = makeManholeGame()
        let source = game.player
        game.handle(.jump)
        guard let event = game.latestActionEvent else {
            Issue.record("Missing manhole event")
            return
        }
        #expect(event.kind == .manhole)
        #expect(event.gadget == .manhole(game.lastManholeTraversal!))
        let destination = game.player
        #expect(event.reverseWaypoints.first?.player == destination)
        #expect(event.reverseWaypoints.last?.player == source)
        _ = game.rewindOne()
        #expect(game.player == source)
    }

    @Test
    func pulloutAndResetEventsRestoreAllAffectedDepths() {
        let pullout = makePulloutSwitchGame(includeSecondGroup: true)
        let originalPullout = pullout.level
        pullout.handle(.jump)
        #expect(pullout.latestActionEvent?.kind == .pulloutSwitch)
        #expect(pullout.latestActionEvent?.blockChanges.count == 2)
        _ = pullout.rewindOne()
        #expect(pullout.level == originalPullout)

        let reset = makeResetSwitchGame()
        let originalReset = reset.level
        reset.handle(.jump)
        #expect(reset.latestActionEvent?.kind == .resetSwitch)
        #expect(reset.latestActionEvent?.blockChanges.count == 3)
        _ = reset.rewindOne()
        #expect(reset.level == originalReset)
    }

    @Test
    func completionRewindRestoresPlayableStateAndMoveCount() {
        let game = LevelCatalog.makeGame(for: 1)
        let setup: [PlayerAction] = [
            .move(.up), .pull, .pull, .jump,
            .move(.up), .pull, .jump, .move(.up)
        ]
        for action in setup { game.handle(action) }
        let movesBeforeFlag = game.moveCount
        game.handle(.move(.down))
        #expect(game.isComplete)
        #expect(game.latestActionEvent?.completedAfter == true)
        _ = game.rewindOne()
        #expect(!game.isComplete)
        #expect(game.moveCount == movesBeforeFlag)
        game.handle(.move(.down))
        #expect(game.isComplete)
    }

    @Test
    func repeatedRewindIsLIFOAndDoesNotCreateHistory() {
        let game = GameState()
        let start = game.player
        game.handle(.move(.left))
        let first = game.player
        game.handle(.move(.right))
        #expect(game.historyCount == 2)
        _ = game.rewindOne()
        #expect(game.player == first)
        #expect(game.historyCount == 1)
        _ = game.rewindOne()
        #expect(game.player == start)
        #expect(game.historyCount == 0)
        #expect(game.rewindOne() == nil)
        #expect(game.historyCount == 0)
    }

    @Test
    func rewindHistoryRemainsBoundedWithCompactEvents() {
        let game = GameState()
        for _ in 0..<70 {
            game.handle(.move(.left))
            game.handle(.move(.right))
        }
        #expect(game.historyCount == GameState.maxHistorySteps)
        #expect(game.latestActionEvent?.blockChanges.isEmpty == true)
    }

    @Test
    @MainActor
    func presentationControllerGatesInputAndReconciles() async {
        let game = GameState()
        game.handle(.move(.left))
        guard let transaction = game.rewindOne() else {
            Issue.record("Missing rewind transaction")
            return
        }
        let controller = RewindPresentationController()
        let task = Task { await controller.play(transaction) }
        await Task.yield()
        #expect(controller.isRewinding)
        #expect(controller.visualPlayerState?.column == transaction.restoredPlayer.column)
        #expect(controller.visualPlayerState?.depth == transaction.restoredPlayer.depth)
        #expect(controller.visualPlayerState?.facing == transaction.event.afterPlayer.facing)
        await task.value
        #expect(!controller.isRewinding)
        #expect(controller.visualPlayerState == transaction.restoredPlayer)
        controller.clearVisualOverride()
        #expect(controller.visualPlayerState == nil)
    }

    @Test
    @MainActor
    func presentationCancellationAlwaysUnlocksControls() async {
        let game = makeManholeGame()
        game.handle(.jump)
        let transaction = game.rewindOne()!
        let controller = RewindPresentationController()
        let task = Task { await controller.play(transaction) }
        await Task.yield()
        controller.cancelAndReconcile(to: game.player, isGrabbing: false)
        task.cancel()
        await task.value
        #expect(!controller.isRewinding)
        #expect(controller.visualPlayerState == game.player)
    }

    // MARK: - Checkpoint 35: advanced block interactions

    @Test
    func directionalTargetingRecordsTheContactFace() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )

        let front = GameState(
            level: board,
            start: PlayerState(column: 2, depth: 3, elevation: 0, facing: .up)
        )
        #expect(front.targetContact?.face == .front)

        let leftSide = GameState(
            level: board,
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .right)
        )
        #expect(leftSide.targetContact?.face == .left)

        let rightSide = GameState(
            level: board,
            start: PlayerState(column: 3, depth: 2, elevation: 0, facing: .left)
        )
        #expect(rightSide.targetContact?.face == .right)

        let behind = GameState(
            level: board,
            start: PlayerState(column: 2, depth: 1, elevation: 0, facing: .down)
        )
        #expect(behind.targetContact == nil)
    }

    @Test
    func sideGrabAndPullRecordContactForRewind() {
        var board = Level(width: 5, height: 2)
        board.setCell(
            x: 2, y: 1,
            cell: .block(colorIndex: 1, pullDepth: 1)
        )
        let game = GameState(
            level: board,
            start: PlayerState(column: 1, depth: 1, elevation: 0, facing: .right)
        )

        game.handle(.grab)
        #expect(game.isGrabbing)
        #expect(game.latestActionEvent?.afterContact?.face == .left)
        game.handle(.move(.down))

        let pull = game.latestActionEvent
        #expect(pull?.kind == .pull)
        #expect(pull?.beforeContact?.face == .left)
        #expect(pull?.afterContact?.grabDirection == .right)
        #expect(pull?.movesSimultaneouslyWithBlocks == true)

        _ = game.rewindOne()
        #expect(game.player.facing == .right)
        #expect(game.player.depth == 1)
        #expect(game.isGrabbing)
        #expect(game.targetContact?.face == .left)
    }

    @Test
    func advancedDevelopmentLevelsStartRetractedWithAttachedGoals() {
        for id in 47...51 {
            let game = LevelCatalog.makeGame(for: id)
            #expect(game.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
            #expect(game.goal != nil)
            if let goal = game.goal {
                let row = game.level.height - goal.elevation
                #expect(game.level.cell(x: goal.column, y: row)?.isOccupied == true)
            }
        }
    }

    @Test
    func advancedDevelopmentLevelsHaveAValidatedFlagRoute() {
        for id in 47...51 {
            let game = LevelCatalog.makeGame(for: id)
            [
                PlayerAction.move(.right),
                .move(.right),
                .move(.up),
                .grab,
                .move(.down),
                .move(.down),
                .releaseGrab,
                .jump,
                .move(.up),
                .move(.down)
            ].forEach(game.handle)
            #expect(
                game.isComplete,
                "Level \(id) ended at \(game.player): \(game.statusText)"
            )
        }
    }

    @Test
    func developmentResetSwitchIsReachableFromItsStart() {
        for id in 42...46 {
            let game = LevelCatalog.makeGame(for: id)
            #expect(game.level.resetSwitches.first?.depth == 4)
            game.handle(.move(.down))
            game.handle(.jump)
            #expect(game.lastResetSwitchActivation != nil)
            #expect(game.player.depth == 4)
        }
    }

    @Test
    func directionalInputPreservesArbitraryAnglesAndNormalizesMagnitude() {
        let diagonal = DirectionalInput(x: 1, y: 1)
        #expect(abs(diagonal.magnitude - 1) < 0.0001)
        #expect(abs(diagonal.vector.x - diagonal.vector.y) < 0.0001)

        let shallow = DirectionalInput(x: 0.8, y: 0.3)
        #expect(shallow.vector.x > shallow.vector.y)
        #expect(shallow.vector.y > 0)
    }

    @Test
    func directionalInputDeadZoneSuppressesJitter() {
        #expect(DirectionalInput(x: 0.04, y: 0.03, deadZone: 0.1) == .zero)
        #expect(DirectionalInput(x: 0.2, y: 0, deadZone: 0.1).isActive)
    }

    @Test
    func continuousDiagonalSpeedMatchesCardinalSpeed() {
        let level = Level(width: 8, height: 1)
        let start = PlayerState(column: 3, depth: 3, elevation: 0, facing: .down)
        let cardinal = GameState(level: level, start: start)
        let diagonal = GameState(level: level, start: start)

        cardinal.beginContinuousMovement()
        cardinal.updateContinuousMovement(
            DirectionalInput(x: 1, y: 0),
            deltaTime: 0.1
        )
        diagonal.beginContinuousMovement()
        diagonal.updateContinuousMovement(
            DirectionalInput(x: 1, y: -1),
            deltaTime: 0.1
        )

        let cardinalDistance = hypot(
            cardinal.player.preciseColumn - start.preciseColumn,
            cardinal.player.preciseDepth - start.preciseDepth
        )
        let diagonalDistance = hypot(
            diagonal.player.preciseColumn - start.preciseColumn,
            diagonal.player.preciseDepth - start.preciseDepth
        )
        #expect(abs(cardinalDistance - diagonalDistance) < 0.001)
    }

    @Test
    func continuousMovementIsFrameRateIndependent() {
        let level = Level(width: 8, height: 1)
        let start = PlayerState(column: 3, depth: 3, elevation: 0, facing: .right)
        let coarse = GameState(level: level, start: start)
        let fine = GameState(level: level, start: start)
        let input = DirectionalInput(x: 0.6, y: -0.8)

        coarse.beginContinuousMovement()
        coarse.updateContinuousMovement(input, deltaTime: 0.1)
        fine.beginContinuousMovement()
        for _ in 0..<10 {
            fine.updateContinuousMovement(input, deltaTime: 0.01)
        }

        #expect(abs(coarse.player.preciseColumn - fine.player.preciseColumn) < 0.001)
        #expect(abs(coarse.player.preciseDepth - fine.player.preciseDepth) < 0.001)
    }

    @Test
    func continuousCollisionPreventsCornerCuttingAndAllowsWallSliding() {
        var level = Level(width: 5, height: 1)
        level.setCell(
            x: 2, y: 0,
            cell: .block(colorIndex: 1, pullDepth: 3)
        )
        let game = GameState(
            level: level,
            start: PlayerState(column: 1, depth: 1, elevation: 0, facing: .right)
        )

        game.beginContinuousMovement()
        for _ in 0..<8 {
            game.updateContinuousMovement(
                DirectionalInput(x: 1, y: -1),
                deltaTime: 0.05
            )
        }

        #expect(game.player.preciseColumn < 1.23)
        #expect(game.player.preciseDepth > 1.4)
    }

    @Test
    func continuousMovementRecordsOneBoundedRewindEvent() {
        let game = GameState(
            level: Level(width: 8, height: 1),
            start: PlayerState(column: 3, depth: 3, elevation: 0, facing: .down)
        )
        let before = game.player
        game.beginContinuousMovement()
        for _ in 0..<40 {
            game.updateContinuousMovement(
                DirectionalInput(x: 0.4, y: -0.2),
                deltaTime: 0.01
            )
        }
        game.endContinuousMovement()

        #expect(game.historyCount == 1)
        #expect(game.moveCount == 1)
        #expect(game.latestActionEvent?.kind == .continuousWalk)
        #expect((game.latestActionEvent?.forwardWaypoints.count ?? 0) <= 19)

        _ = game.rewindOne()
        #expect(game.player == before)
        #expect(game.moveCount == 0)
    }

    @Test
    func classicMovementResynchronizesFractionalRuntimePosition() {
        let game = GameState(
            level: Level(width: 8, height: 1),
            start: PlayerState(column: 3, depth: 3, elevation: 0, facing: .down)
        )
        game.beginContinuousMovement()
        game.updateContinuousMovement(
            DirectionalInput(x: 1, y: 0),
            deltaTime: 0.05
        )
        game.endContinuousMovement()
        game.handle(.move(.down))

        #expect(game.player.preciseColumn == Float(game.player.column))
        #expect(game.player.preciseDepth == Float(game.player.depth))
        #expect(game.player.facingAngle == game.player.facing.angle)
    }

    @Test
    func playerStateEncodingKeepsLegacyRuntimeFormat() throws {
        let player = PlayerState(
            column: 2, depth: 3, elevation: 1, facing: .left,
            preciseColumn: 2.25, preciseDepth: 2.75, facingAngle: 0.4
        )
        let data = try JSONEncoder().encode(player)
        let object = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        #expect(object["preciseColumn"] == nil)
        #expect(object["preciseDepth"] == nil)
        #expect(object["facingAngle"] == nil)

        let decoded = try JSONDecoder().decode(PlayerState.self, from: data)
        #expect(decoded.preciseColumn == 2)
        #expect(decoded.preciseDepth == 3)
        #expect(decoded.facingAngle == GridDirection.left.angle)
    }

    @Test
    func continuousFacingRotatesTowardInputWithoutCardinalSnap() {
        let game = GameState(
            level: Level(width: 8, height: 1),
            start: PlayerState(column: 3, depth: 3, elevation: 0, facing: .down)
        )
        game.beginContinuousMovement()
        game.updateContinuousMovement(
            DirectionalInput(x: 1, y: 0),
            deltaTime: 0.01
        )

        #expect(game.player.facing == .right)
        #expect(game.player.facingAngle > 0)
        #expect(game.player.facingAngle < .pi / 2)
    }

    @Test
    func arbitraryAngleLedgeExitRecordsTwoPhaseFall() {
        var level = Level(width: 4, height: 2)
        level.setCell(
            x: 1, y: 1,
            cell: .block(colorIndex: 1, pullDepth: 2)
        )
        let game = GameState(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 1, facing: .right)
        )
        game.beginContinuousMovement()
        for _ in 0..<5 {
            game.updateContinuousMovement(
                DirectionalInput(x: 1, y: -0.15),
                deltaTime: 0.05
            )
        }
        #expect(game.isAirborne)
        for _ in 0..<120 where game.isAirborne {
            game.updateAirborneMovement(
                input: DirectionalInput(x: 1, y: -0.15),
                deltaTime: 0.01
            )
        }

        #expect(game.player.elevation == 0)
        guard let event = game.latestActionEvent else {
            Issue.record("Expected a continuous fall event")
            return
        }
        #expect(event.kind == .airborneFall)
        #expect(event.forwardWaypoints.contains {
            $0.pose == .walk && $0.player.elevation == 1
        })
        #expect(event.forwardWaypoints.contains {
            $0.pose == .fall && $0.player.elevation == 0
        })
    }

    @Test
    func cancellingEmptyContinuousInputCreatesNoHistory() {
        let game = GameState()
        game.beginContinuousMovement()
        game.endContinuousMovement(cancelled: true)
        #expect(game.historyCount == 0)
        #expect(game.moveCount == 0)
    }

    @Test
    func airborneJumpPreservesFractionalLaunchAndArbitraryDirection() {
        let start = PlayerState(
            column: 2, depth: 2, elevation: 0, facing: .right,
            preciseColumn: 2.25, preciseDepth: 2.35, facingAngle: 0.4
        )
        let game = GameState(level: Level(width: 7, height: 1), start: start)
        let input = DirectionalInput(x: 0.6, y: -0.8)
        #expect(game.beginAirborneJump(input: input))
        game.updateAirborneMovement(input: input, deltaTime: 0.05)

        #expect(game.player.preciseColumn > start.preciseColumn)
        #expect(game.player.preciseDepth > start.preciseDepth)
        #expect(game.airborneVerticalOffset > 0)
    }

    @Test
    func normalizedDiagonalJumpMatchesCardinalHorizontalRange() {
        let start = PlayerState(column: 3, depth: 2, elevation: 0, facing: .right)
        let level = Level(width: 8, height: 1)
        let cardinal = GameState(level: level, start: start)
        let diagonal = GameState(level: level, start: start)
        let right = DirectionalInput(x: 1, y: 0)
        let diagonalInput = DirectionalInput(x: 1, y: -1)
        #expect(cardinal.beginAirborneJump(input: right))
        #expect(diagonal.beginAirborneJump(input: diagonalInput))
        for _ in 0..<20 {
            cardinal.updateAirborneMovement(input: right, deltaTime: 0.01)
            diagonal.updateAirborneMovement(input: diagonalInput, deltaTime: 0.01)
        }
        let cardinalDistance = hypot(
            cardinal.player.preciseColumn - start.preciseColumn,
            cardinal.player.preciseDepth - start.preciseDepth
        )
        let diagonalDistance = hypot(
            diagonal.player.preciseColumn - start.preciseColumn,
            diagonal.player.preciseDepth - start.preciseDepth
        )
        #expect(abs(cardinalDistance - diagonalDistance) < 0.002)
    }

    @Test
    func standingJumpReturnsToFractionalLaunchPosition() {
        let start = PlayerState(
            column: 2, depth: 2, elevation: 0, facing: .up,
            preciseColumn: 2.3, preciseDepth: 2.2
        )
        let game = GameState(level: Level(width: 6, height: 1), start: start)
        #expect(game.beginAirborneJump(input: .zero))
        for _ in 0..<120 where game.isAirborne {
            game.updateAirborneMovement(input: .zero, deltaTime: 0.01)
        }
        #expect(!game.isAirborne)
        #expect(abs(game.player.preciseColumn - start.preciseColumn) < 0.001)
        #expect(abs(game.player.preciseDepth - start.preciseDepth) < 0.001)
        #expect(game.moveCount == 1)
    }

    @Test
    func airborneSteeringCanReverseDirectionButRemainsBounded() {
        let game = GameState(
            level: Level(width: 9, height: 1),
            start: PlayerState(column: 4, depth: 2, elevation: 0, facing: .right)
        )
        let right = DirectionalInput(x: 1, y: 0)
        let left = DirectionalInput(x: -1, y: 0)
        #expect(game.beginAirborneJump(input: right))
        for _ in 0..<20 {
            game.updateAirborneMovement(input: right, deltaTime: 0.01)
        }
        let turningPoint = game.player.preciseColumn
        for _ in 0..<35 where game.isAirborne {
            game.updateAirborneMovement(input: left, deltaTime: 0.01)
        }
        #expect(game.player.preciseColumn < turningPoint + 0.30)
        #expect(abs(game.player.preciseColumn - 4) < 1.1)
    }

    @Test
    func repeatedJumpCannotRestartActiveAirborneTransaction() {
        let game = GameState()
        #expect(game.beginAirborneJump(input: .zero))
        #expect(!game.beginAirborneJump(input: DirectionalInput(x: 1, y: 0)))
        #expect(game.historyCount == 0)
    }

    @Test
    func airborneSimulationIsFrameRateIndependent() {
        let level = Level(width: 8, height: 1)
        let start = PlayerState(column: 3, depth: 2, elevation: 0, facing: .right)
        let coarse = GameState(level: level, start: start)
        let fine = GameState(level: level, start: start)
        let input = DirectionalInput(x: 0.8, y: -0.6)
        #expect(coarse.beginAirborneJump(input: input))
        #expect(fine.beginAirborneJump(input: input))
        for _ in 0..<10 { coarse.updateAirborneMovement(input: input, deltaTime: 0.02) }
        for _ in 0..<20 { fine.updateAirborneMovement(input: input, deltaTime: 0.01) }
        #expect(abs(coarse.player.preciseColumn - fine.player.preciseColumn) < 0.002)
        #expect(abs(coarse.player.preciseDepth - fine.player.preciseDepth) < 0.002)
        #expect(abs(coarse.airborneVerticalOffset - fine.airborneVerticalOffset) < 0.01)
    }

    @Test
    func airborneCollisionPreventsPassingThroughBlockFace() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1, pullDepth: 3))
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1, pullDepth: 3))
        let game = GameState(
            level: level,
            start: PlayerState(column: 1, depth: 1, elevation: 0, facing: .right)
        )
        let input = DirectionalInput(x: 1, y: 0)
        #expect(game.beginAirborneJump(input: input))
        for _ in 0..<30 { game.updateAirborneMovement(input: input, deltaTime: 0.01) }
        #expect(game.player.preciseColumn < 1.23)
    }

    @Test
    func airborneJumpLandsOnReachableExtendedBlock() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1, pullDepth: 2))
        let game = GameState(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .right)
        )
        let input = DirectionalInput(x: 1, y: 0)
        #expect(game.beginAirborneJump(input: input))
        for _ in 0..<120 where game.isAirborne {
            game.updateAirborneMovement(input: input, deltaTime: 0.01)
        }
        #expect(game.player.elevation == 1)
        #expect(game.latestActionEvent?.kind == .airborneJump)
    }

    @Test
    func airborneRewindRestoresExactFractionalLaunchState() {
        let start = PlayerState(
            column: 3, depth: 2, elevation: 0, facing: .right,
            preciseColumn: 3.2, preciseDepth: 2.1, facingAngle: 0.7
        )
        let game = GameState(level: Level(width: 8, height: 1), start: start)
        let input = DirectionalInput(x: 0.7, y: -0.4)
        #expect(game.beginAirborneJump(input: input))
        for _ in 0..<120 where game.isAirborne {
            game.updateAirborneMovement(input: input, deltaTime: 0.01)
        }
        let event = game.latestActionEvent
        #expect((event?.forwardWaypoints.count ?? 0) <= 25)
        #expect(event?.forwardWaypoints.contains { $0.verticalOffset > 0.5 } == true)
        _ = game.rewindOne()
        #expect(game.player == start)
        #expect(game.moveCount == 0)
    }

    @Test
    func resetCancelsAirborneStateAndRestoresInitialPlayer() {
        let game = GameState()
        let initial = game.player
        #expect(game.beginAirborneJump(input: DirectionalInput(x: 1, y: 0)))
        game.updateAirborneMovement(
            input: DirectionalInput(x: 1, y: 0), deltaTime: 0.1
        )
        game.handle(.reset)
        #expect(!game.isAirborne)
        #expect(game.player == initial)
        #expect(game.historyCount == 0)
    }

    @Test
    func airborneReleaseDeceleratesWithoutChangingFacingAbruptly() {
        let game = GameState(
            level: Level(width: 8, height: 1),
            start: PlayerState(column: 3, depth: 2, elevation: 0, facing: .right)
        )
        let input = DirectionalInput(x: 1, y: 0)
        #expect(game.beginAirborneJump(input: input))
        for _ in 0..<10 { game.updateAirborneMovement(input: input, deltaTime: 0.01) }
        let releasePoint = game.player.preciseColumn
        for _ in 0..<10 { game.updateAirborneMovement(input: .zero, deltaTime: 0.01) }
        #expect(game.player.preciseColumn > releasePoint)
        #expect(game.player.preciseColumn - releasePoint < 0.14)
        #expect(game.player.facing == .right)
    }

    @Test
    func overheadBlockStopsUpwardAirborneMotion() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1, pullDepth: 3))
        let game = GameState(
            level: level,
            start: PlayerState(column: 2, depth: 2, elevation: 0, facing: .up)
        )
        #expect(game.beginAirborneJump(input: .zero))
        var highest: Float = 0
        for _ in 0..<120 where game.isAirborne {
            game.updateAirborneMovement(input: .zero, deltaTime: 0.01)
            highest = max(highest, game.airborneVerticalOffset)
        }
        #expect(highest < 0.40)
        #expect(game.player.elevation == 0)
    }

    @Test
    func tapToMoveControlModeHasStablePreferenceValue() {
        #expect(GameControlMode(rawValue: "tapToMove") == .tapToMove)
        #expect(GameControlMode(rawValue: "invisible") == .invisible)
        #expect(GameControlMode.allCases.count == 4)
        #expect(GameControlMode.tapToMove.title.contains("Contextual"))
    }

    @Test
    func tapPlannerPrefersDirectSafeRoute() {
        let level = Level(width: 8, height: 1)
        let result = TapRoutePlanner.route(
            in: level, from: [1, 2], to: [5.25, 2.25], elevation: 0
        )
        guard case .ready(let route) = result else {
            Issue.record("Expected a direct route")
            return
        }
        #expect(route == [SIMD2<Float>(5.25, 2.25)])
    }

    @Test
    func tapPlannerNavigatesAroundBlockingGeometry() {
        var level = Level(width: 7, height: 1)
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 1, pullDepth: 2))
        let result = TapRoutePlanner.route(
            in: level, from: [1, 2], to: [5, 2], elevation: 0
        )
        guard case .ready(let route) = result else {
            Issue.record("Expected an obstacle route")
            return
        }
        #expect(route.count > 1)
        #expect(route.count <= TapRoutePlanner.maximumWaypoints)
        #expect(route.contains { $0.y > 2.5 })
    }

    @Test
    func tapPlannerRejectsUnreachableAndOutOfBoundsDestinations() {
        let level = Level(width: 5, height: 1)
        #expect(TapRoutePlanner.route(
            in: level, from: [2, 2], to: [-1, 2], elevation: 0
        ) == .unreachable)
        #expect(TapRoutePlanner.route(
            in: level, from: [2, 2], to: [2, 7], elevation: 0
        ) == .unreachable)
    }

    @Test
    func tapPlannerRejectsUnsupportedElevatedSurface() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 1, pullDepth: 1))
        #expect(!TapRoutePlanner.isSafe([3, 1], elevation: 1, in: level))
        #expect(TapRoutePlanner.route(
            in: level, from: [1, 1], to: [3, 1], elevation: 1
        ) == .unreachable)
    }

    @Test
    func tapPlannerPreventsDiagonalCornerCutting() {
        var level = Level(width: 5, height: 1)
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1, pullDepth: 2))
        #expect(!TapRoutePlanner.segmentIsSafe(
            from: [1.4, 2.8], to: [2.8, 1.4], elevation: 0, in: level
        ))
    }

    @Test
    func tapPlannerSupportsPhysicallyValidNarrowWalkway() {
        var level = Level(width: 7, height: 1)
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1, pullDepth: 1))
        level.setCell(x: 4, y: 0, cell: .block(colorIndex: 2, pullDepth: 1))
        #expect(TapRoutePlanner.isSafe([3, 2], elevation: 0, in: level))
        guard case .ready = TapRoutePlanner.route(
            in: level, from: [3, 2], to: [3, 4], elevation: 0
        ) else {
            Issue.record("Expected the center walkway to remain navigable")
            return
        }
    }

    @Test
    func sceneSelectionResolvesGroundAndRejectsScenery() {
        let level = Level(width: 5, height: 1)
        let point = BoardRenderer.playerPosition(
            for: PlayerState(column: 2, depth: 3, elevation: 0, facing: .up),
            in: level
        )
        guard case .surface(let position, let elevation) = TapSceneSelection.resolve(
            entityName: TapSceneSelection.groundName,
            hitPoint: point,
            level: level
        ) else {
            Issue.record("Expected ground selection")
            return
        }
        #expect(abs(position.x - 2) < 0.01)
        #expect(abs(position.y - 3.6) < 0.01)
        #expect(elevation == 0)
        #expect(TapSceneSelection.resolve(
            entityName: "Backboard", hitPoint: .zero, level: level
        ) == nil)
    }

    @Test
    func sceneSelectionResolvesBlockTopAndFrontContact() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1, pullDepth: 2))
        let center = BoardRenderer.blockCenter(x: 2, y: 1, in: level)
        let name = "\(TapSceneSelection.blockPrefix)2_1"
        let topPoint = SIMD3<Float>(center.x, center.y + 0.053, 0.1)
        guard case .surface(_, let elevation) = TapSceneSelection.resolve(
            entityName: name, hitPoint: topPoint, level: level
        ) else {
            Issue.record("Expected block top")
            return
        }
        #expect(elevation == 1)

        let frontPoint = SIMD3<Float>(
            center.x, center.y, BoardRenderer.frontZ(for: 2)
        )
        guard case .blockFace(let cell, let face, let approach, let faceElevation) =
                TapSceneSelection.resolve(
                    entityName: name, hitPoint: frontPoint, level: level
                ) else {
            Issue.record("Expected front contact")
            return
        }
        #expect(cell == GridCellPosition(x: 2, y: 1))
        #expect(face == .front)
        #expect(approach.y > 2.5)
        #expect(faceElevation == 0)
    }

    @Test
    func sceneSelectionResolvesExposedSideContacts() {
        var level = Level(width: 5, height: 1)
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1, pullDepth: 2))
        let center = BoardRenderer.blockCenter(x: 2, y: 0, in: level)
        let name = "\(TapSceneSelection.blockPrefix)2_0"
        let leftPoint = SIMD3<Float>(center.x - 0.053, center.y, 0.1)
        guard case .blockFace(_, let face, let approach, _) = TapSceneSelection.resolve(
            entityName: name, hitPoint: leftPoint, level: level
        ) else {
            Issue.record("Expected side contact")
            return
        }
        #expect(face == .left)
        #expect(approach.x == 1)
    }

    @Test
    func navigationControllerReplacesAndCancelsDestination() {
        let controller = TapNavigationController()
        controller.select(
            .surface(position: [1, 2], elevation: 0),
            route: .ready([[0.5, 2], [1, 2]])
        )
        let firstRevision = controller.revision
        controller.select(
            .surface(position: [3, 2], elevation: 0),
            route: .ready([[3, 2]])
        )
        #expect(controller.revision > firstRevision)
        #expect(controller.waypoints == [[3, 2]])
        controller.cancel()
        #expect(!controller.isNavigating)
        #expect(controller.selectedTarget == nil)
    }

    @Test
    func tapRouteExecutionUsesContinuousMovementAndRewindsActualPath() {
        let game = GameState(
            level: Level(width: 8, height: 1),
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .right)
        )
        let start = game.player
        let destination = SIMD2<Float>(4, 2)
        game.beginContinuousMovement()
        for _ in 0..<100 {
            let current = SIMD2<Float>(game.player.preciseColumn, game.player.preciseDepth)
            let offset = destination - current
            if simd_length(offset) <= TapRoutePlanner.arrivalTolerance { break }
            game.updateContinuousMovement(
                DirectionalInput(x: offset.x, y: -offset.y), deltaTime: 1.0 / 60.0
            )
        }
        game.endContinuousMovement()
        #expect(abs(game.player.preciseColumn - 4) < 0.1)
        #expect(game.latestActionEvent?.kind == .continuousWalk)
        #expect((game.latestActionEvent?.forwardWaypoints.count ?? 0) > 1)
        _ = game.rewindOne()
        #expect(game.player == start)
    }

    // MARK: - Checkpoint 39: Control customization and accessibility

    @Test
    func controlPreferencesUseSafeDefaults() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ControlPreferences(defaults: defaults)
        #expect(preferences.controlMode == .invisible)
        #expect(preferences.handedness == .right)
        #expect(preferences.controlScale == 1)
        #expect(preferences.controlOpacity == 1)
        #expect(preferences.analogSensitivity == 1)
        #expect(preferences.analogDeadZone == 0.25)
        #expect(preferences.hapticsEnabled)
        #expect(!preferences.showInvisibleGuides)
    }

    @Test
    func controlPreferencesPersistAndKeepLegacyModeKey() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let original = ControlPreferences(defaults: defaults)
        original.controlMode = .tapToMove
        original.handedness = .left
        original.controlScale = 1.2
        original.grabBehavior = .toggle
        let reopened = ControlPreferences(defaults: defaults)
        #expect(defaults.string(forKey: "PushNMove.controlMode.v1") == "tapToMove")
        #expect(reopened.controlMode == .tapToMove)
        #expect(reopened.handedness == .left)
        #expect(reopened.controlScale == 1.2)
        #expect(reopened.grabBehavior == .toggle)
    }

    @Test
    func invalidStoredControlPreferencesFallBackSafely() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("future-mode", forKey: ControlPreferences.Keys.controlMode)
        defaults.set("ambidextrous", forKey: ControlPreferences.Keys.handedness)
        defaults.set(9.0, forKey: ControlPreferences.Keys.controlScale)
        defaults.set(Double.nan, forKey: ControlPreferences.Keys.analogSensitivity)
        let preferences = ControlPreferences(defaults: defaults)
        #expect(preferences.controlMode == .invisible)
        #expect(preferences.handedness == .right)
        #expect(preferences.controlScale == 1)
        #expect(preferences.analogSensitivity == 1)
    }

    @Test
    func restoreControlDefaultsDoesNotClearUnrelatedProgress() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set([1, 2], forKey: "PushNMove.completedLevels.v1")
        let preferences = ControlPreferences(defaults: defaults)
        preferences.controlMode = .buttons
        preferences.hapticsEnabled = false
        preferences.restoreDefaults()
        #expect(preferences.controlMode == .invisible)
        #expect(preferences.hapticsEnabled)
        #expect(defaults.array(forKey: "PushNMove.completedLevels.v1") as? [Int] == [1, 2])
    }

    @Test
    func handednessMirrorsTouchRegionsWithoutChangingDirections() {
        #expect(InvisibleTouchRules.region(for: 20, width: 200, handedness: .right) == .movement)
        #expect(InvisibleTouchRules.region(for: 180, width: 200, handedness: .left) == .movement)
        #expect(InvisibleTouchRules.direction(for: CGSize(width: 40, height: 0)) == .right)
    }

    @Test
    func controlScaleAndOpacityClampAtSupportedBounds() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ControlPreferences(defaults: defaults)
        preferences.controlScale = 5
        preferences.controlOpacity = -2
        #expect(preferences.controlScale == 1.3)
        #expect(preferences.controlOpacity == 0.4)
    }

    @Test
    func sensitivityChangesResponseButNotNormalizedMaximum() {
        let low = VisibleJoystickRules.input(for: CGSize(width: 18, height: 0), sensitivity: 0.6, deadZone: 0.25)
        let high = VisibleJoystickRules.input(for: CGSize(width: 18, height: 0), sensitivity: 1.6, deadZone: 0.25)
        let beyond = VisibleJoystickRules.input(for: CGSize(width: 200, height: 0), sensitivity: 1.6, deadZone: 0.25)
        #expect(high.magnitude > low.magnitude)
        #expect(beyond.magnitude <= 1)
    }

    @Test
    func configurableDeadZoneSuppressesSmallAnalogMotion() {
        let suppressed = VisibleJoystickRules.input(for: CGSize(width: 5, height: 0), deadZone: 0.25)
        let accepted = VisibleJoystickRules.input(for: CGSize(width: 5, height: 0), deadZone: 0.05)
        #expect(!suppressed.isActive)
        #expect(accepted.isActive)
    }

    @Test
    func grabBehaviorMapsHoldAndToggleToAuthoritativeActions() {
        #expect(!InvisibleTouchRules.holdAction(isGrabbing: true, behavior: .hold).isReleaseGrab)
        #expect(InvisibleTouchRules.holdAction(isGrabbing: true, behavior: .toggle).isReleaseGrab)
    }

    @Test
    func hapticRoutingCanBeDisabledWithoutChangingFeedbackKind() {
        #expect(HapticFeedbackRouter.shouldPlay(.success, enabled: true))
        #expect(!HapticFeedbackRouter.shouldPlay(.success, enabled: false))
    }

    @Test
    func effectiveReducedMotionCombinesSystemAndGamePreferences() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ControlPreferences(defaults: defaults)
        #expect(!preferences.effectiveReducedMotion(systemReduceMotion: false))
        #expect(preferences.effectiveReducedMotion(systemReduceMotion: true))
        preferences.reducedDecorativeMotion = true
        #expect(preferences.effectiveReducedMotion(systemReduceMotion: false))
    }

    @Test
    func nonColorPuzzleIdentifiersAreStableAndDistinct() {
        #expect(PuzzleVisualIdentifier.symbol(for: 2) == PuzzleVisualIdentifier.symbol(for: 2))
        #expect(PuzzleVisualIdentifier.symbol(for: 2) != PuzzleVisualIdentifier.symbol(for: 3))
    }

    @Test
    func controlModesProvideAccessibleDescriptions() {
        for mode in GameControlMode.allCases {
            #expect(!mode.accessibilityDescription.isEmpty)
        }
    }

    private func isolatedDefaults() -> (UserDefaults, String) {
        let suite = "PushNMove.ControlPreferences.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }
}
