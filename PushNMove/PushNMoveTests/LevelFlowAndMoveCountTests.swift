import Foundation
import Testing
@testable import PushNMove

@MainActor
struct LevelFlowAndMoveCountTests {
    @Test func levelsAreListedInAscendingIDOrderWithConsecutiveDisplayNumbers() {
        let ids = LevelCatalog.levels.map(\.id)
        #expect(ids == ids.sorted())
        #expect(Set(ids).count == ids.count)
        let numbers = ids.map(LevelCatalog.displayNumber(for:))
        #expect(numbers == Array(1...ids.count))
        // Stable internal IDs are unchanged, so saved progress still matches.
        #expect(ids.first == 1)
        #expect(LevelCatalog.displayNumber(for: 32) == 4)
        #expect(LevelCatalog.displayNumber(for: 51) == ids.count)
    }

    @Test func nextLevelFollowsListOrder() {
        let ids = LevelCatalog.levels.map(\.id)
        for (index, id) in ids.enumerated().dropLast() {
            #expect(LevelCatalog.nextID(after: id) == ids[index + 1])
        }
        #expect(LevelCatalog.nextID(after: ids.last!) == nil)
    }

    @Test func continuousWalkCountsOneMovePerCellEntered() {
        let game = LevelCatalog.makeGame(for: 1)
        let startColumn = game.player.column
        game.beginContinuousMovement()
        let input = DirectionalInput(x: startColumn > game.level.width / 2 ? -1 : 1, y: 0)
        for _ in 0..<40 {
            game.updateContinuousMovement(input, deltaTime: 1.0 / 60.0)
        }
        game.endContinuousMovement()
        let crossed = abs(game.player.column - startColumn)
        #expect(crossed >= 1)
        #expect(game.moveCount == crossed)
    }

    @Test func tinyNudgeWithinACellIsNotAMove() {
        let game = LevelCatalog.makeGame(for: 1)
        game.beginContinuousMovement()
        game.updateContinuousMovement(DirectionalInput(x: 1, y: 0), deltaTime: 0.01)
        game.endContinuousMovement()
        #expect(game.moveCount == 0)
    }

    @Test func bestScoresUseVersionTwoKeyAndIgnoreVersionOne() {
        let suite = "LevelFlowAndMoveCountTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set([1], forKey: "PushNMove.completedLevels.v1")
        defaults.set(["1": 38], forKey: "PushNMove.bestMoveCounts.v1")
        let progress = LevelProgress(defaults: defaults)
        #expect(progress.isComplete(1))
        #expect(progress.bestMoves(for: 1) == nil)
        progress.recordCompletion(levelID: 1, moves: 9)
        #expect(LevelProgress(defaults: defaults).bestMoves(for: 1) == 9)
        #expect(LevelProgress.bestStorageKey == "PushNMove.bestMoveCounts.v2")
    }
}
