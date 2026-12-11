import Foundation
import Testing
@testable import PushNMove

struct Batch4IntegrationTests {


    @Test func tutorialRejectsWrongEventsAndAdvancesOnMatchingEvents() {
        var progress = TutorialProgress()
        let rejected = progress.consume(.grabbed)
        let moved = progress.consume(.moved)
        let objective = progress.currentStep?.objective
        let grabbed = progress.consume(.grabbed)
        #expect(!rejected)
        #expect(moved)
        #expect(objective == .grab)
        #expect(grabbed)
    }

    @Test func tutorialSkipDoesNotLookLikeCompletion() {
        var progress = TutorialProgress()
        progress.skip()
        #expect(progress.isFinished)
        #expect(progress.currentStep == nil)
    }

    @Test func previewMetadataUsesActualLevelData() {
        let game = LevelCatalog.makeGame(for: 1)
        let metadata = LevelPreviewMetadata.make(id: "1", name: "First", level: game.level)
        #expect(metadata.width == game.level.width)
        #expect(metadata.height == game.level.height)
        #expect(metadata.occupiedCellCount == game.level.cells.filter(\.isOccupied).count)
    }


    @Test func advancedTransformRejectsOutOfBoundsMove() {
        var level = LevelCatalog.makeGame(for: 1).level
        let selection = EditorRegionSelection.make(
            mode: .cell,
            start: GridCellPosition(x: 0, y: 0),
            end: GridCellPosition(x: 0, y: 0),
            in: level
        )
        let result = AdvancedEditorTools.transform(level, selection: selection, operation: .move(dx: -1, dy: 0))
        #expect(result == .failure(.outOfBounds))
    }

}
