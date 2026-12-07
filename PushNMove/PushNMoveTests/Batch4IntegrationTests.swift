import Foundation
import Testing
@testable import PushNMove

struct Batch4IntegrationTests {
    @Test func controllerInterpreterUsesEdgeTriggeredActionsAndCancelsMovement() {
        var interpreter = ControllerGameplayInterpreter()
        let mapper = ControllerInputMapper(deadZone: 0.2)
        let held = ControllerInputSnapshot(
            leftStick: ControllerVector(x: 0.8, y: 0),
            jumpPressed: true
        )
        let first = interpreter.actions(from: held, using: mapper)
        #expect(first.contains(.jump))
        #expect(first.contains { if case .move = $0 { return true }; return false })
        let repeated = interpreter.actions(from: held, using: mapper)
        #expect(!repeated.contains(.jump))
        let released = interpreter.actions(from: ControllerInputSnapshot(), using: mapper)
        #expect(released.contains(.move(.zero)))
    }

    @Test func campaignUnlocksOnlyAfterPreviousChapter() {
        let defaults = UserDefaults(suiteName: "Batch4IntegrationTests.campaign")!
        defaults.removePersistentDomain(forName: "Batch4IntegrationTests.campaign")
        let progress = LevelProgress(defaults: defaults)
        #expect(CampaignCatalog.chapters.first!.isUnlocked(using: progress))
        #expect(!CampaignCatalog.chapters[1].isUnlocked(using: progress))
        for id in CampaignCatalog.chapters[0].levelIDs { progress.markComplete(id) }
        #expect(CampaignCatalog.chapters[1].isUnlocked(using: progress))
    }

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

    @Test func campaignContainsStableExistingLevelIdentifiers() {
        let ids = Set(LevelCatalog.levels.map(\.id))
        #expect(CampaignCatalog.chapters.flatMap(\.levelIDs).allSatisfy { ids.contains($0) })
        #expect(Set(CampaignCatalog.requiredLevelIDs) == Set([1, 2, 3]))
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

    @Test func chapterNextAvailableUsesProgress() {
        let defaults = UserDefaults(suiteName: "Batch4IntegrationTests.next")!
        defaults.removePersistentDomain(forName: "Batch4IntegrationTests.next")
        let progress = LevelProgress(defaults: defaults)
        #expect(CampaignCatalog.nextAvailable(after: 1, progress: progress) == nil)
        progress.markComplete(1)
        #expect(CampaignCatalog.nextAvailable(after: 1, progress: progress) == 2)
    }
}
