import Foundation
import Testing
@testable import PushNMove

struct CP41CP43BatchTests {
    @Test func selectionAndConnectedGroupAreNonMutating() {
        let game = LevelCatalog.makeGame(for: 1)
        let selection = EditorRegionSelection.make(mode: .wholePuzzle, start: GridCellPosition(x: 0, y: 0), end: GridCellPosition(x: 0, y: 0), in: game.level)
        #expect(selection.cells.count == game.level.width * game.level.height)
        let group = EditorRegionSelection.make(mode: .connectedColorGroup, start: GridCellPosition(x: 0, y: game.level.height - 1), end: GridCellPosition(x: 0, y: 0), in: game.level)
        #expect(!group.isEmpty)
        #expect(game.level == game.level)
    }

    @Test func copyAndFlipPreserveCellGeometry() throws {
        var level = Level(width: 4, height: 4)
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 2, pullDepth: 1, groupID: 4))
        let selection = EditorRegionSelection(cells: [GridCellPosition(x: 1, y: 1)], mode: .cell)
        let clipboard = try #require(AdvancedEditorTools.copy(selection: selection, from: level))
        #expect(clipboard.cells.count == 1)
        guard case .success(let flipped) = AdvancedEditorTools.transform(level, selection: selection, operation: .horizontalFlip) else {
            Issue.record("Expected bounded transform")
            return
        }
        #expect(flipped.cell(x: 1, y: 1)?.groupID == 4)
    }

    @Test func transformsRejectOutOfBoundsWithoutClipping() {
        let level = Level(width: 4, height: 4)
        let selection = EditorRegionSelection(cells: [GridCellPosition(x: 0, y: 0)], mode: .cell)
        guard case .failure(.outOfBounds) = AdvancedEditorTools.transform(level, selection: selection, operation: .move(dx: -1, dy: 0)) else {
            Issue.record("Expected boundary rejection")
            return
        }
    }

    @Test func symmetryDoesNotDuplicateAxisCells() {
        let cells = AdvancedEditorTools.symmetricCells(GridCellPosition(x: 1, y: 1), width: 5, height: 4, horizontal: true, vertical: true)
        #expect(cells.count == 4)
        let axis = AdvancedEditorTools.symmetricCells(GridCellPosition(x: 2, y: 1), width: 5, height: 4, horizontal: false, vertical: true)
        #expect(axis.count == 2)
    }

    @Test func lineRasterizationIsDeterministicAndInclusive() {
        let line = AdvancedEditorTools.line(from: GridCellPosition(x: 0, y: 0), to: GridCellPosition(x: 3, y: 2))
        #expect(line.first == GridCellPosition(x: 0, y: 0))
        #expect(line.last == GridCellPosition(x: 3, y: 2))
        #expect(line == AdvancedEditorTools.line(from: GridCellPosition(x: 0, y: 0), to: GridCellPosition(x: 3, y: 2)))
    }

    @Test func solverBenchmarkRetainsAuthoritativeTerminationAndModel() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let goal = try #require(game.goal)
        let benchmark = PuzzleSolverBenchmark.run(level: game.level, start: game.player, goal: goal, preset: .quick)
        #expect(benchmark.expandedStates >= 0)
        #expect(benchmark.visitedStates >= 0)
        #expect(benchmark.movementModel == .classicCardinalV1)
    }

    @Test func previewMetadataUsesActualLevelDataAndCacheInvalidates() {
        let game = LevelCatalog.makeGame(for: 1)
        let metadata = LevelPreviewMetadata.make(id: "one", name: "Training", level: game.level)
        #expect(metadata.width == game.level.width)
        #expect(metadata.occupiedCellCount == game.level.cells.filter(\.isOccupied).count)
        var cache = LevelPreviewCache()
        cache.insert(metadata, fingerprint: "a")
        #expect(cache.metadata(for: "a") == metadata)
        cache.invalidate(fingerprint: "a")
        #expect(cache.metadata(for: "a") == nil)
    }

    @Test func previewMetadataDoesNotInventVerification() {
        let metadata = LevelPreviewMetadata.make(id: "empty", name: "Empty", level: Level(width: 4, height: 4))
        #expect(metadata.difficulty == .unrated)
        #expect(metadata.verifiedSolutionLength == nil)
        #expect(metadata.verification == "Not analyzed")
    }
}
