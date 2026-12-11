import Foundation
import Testing
@testable import PushNMove

@MainActor
struct CP59FlexibleGoalAndGizmoTests {
    @Test func legacyGoalsRemainOnTopRow() {
        let draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1)

        #expect(draft.goalRow == 0)
        #expect(draft.makeGame().goal?.elevation == draft.level.height)
    }

    @Test func intermediateGoalUsesActualRowElevationAndDepth() {
        var level = supportedLevel()
        level.setCell(x: 1, y: 2, cell: .block(colorIndex: 2, pullDepth: 3))
        let draft = LevelEditorDraft(level: level, goalColumn: 1, goalRow: 2)
        let game = draft.makeGame()

        #expect(game.goal?.elevation == 2)
        #expect(game.goal?.flagBlockCell(in: game.level) == GridCellPosition(x: 1, y: 2))
        #expect(game.level.cell(x: 1, y: 2)?.pullDepth == 3)
    }

    @Test func placingGoalRequiresAStandableSupportCell() {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1)

        #expect(!draft.placePuzzleObject(.goalFlag, x: 2, y: 1, colorIndex: 1, resetDepth: 1).isEmpty)
        _ = draft.placePuzzleObject(.goalFlag, x: 1, y: 1, colorIndex: 1, resetDepth: 1)
        #expect(draft.goalColumn == 1)
        #expect(draft.goalRow == 1)
    }

    @Test func walkingOntoIntermediateGoalCompletesAndUndoRestoresIt() {
        var level = Level(width: 5, height: 4)
        level.setCell(x: 2, y: 2, cell: .block(colorIndex: 1, pullDepth: 2))
        level.setCell(x: 3, y: 2, cell: .block(colorIndex: 2, pullDepth: 2))
        let start = PlayerState(column: 3, depth: 2, elevation: 2, facing: .left)
        let game = GameState(level: level, start: start, goal: LevelGoal(column: 2, depth: 1, elevation: 2))

        game.handle(.move(.left))
        #expect(game.isComplete)
        game.handle(.undo)
        #expect(!game.isComplete)
        #expect(game.player == start)
    }

    @Test func solverVerifiesAnIntermediateGoalRoute() {
        var level = Level(width: 5, height: 4)
        level.setCell(x: 2, y: 2, cell: .block(colorIndex: 1, pullDepth: 2))
        level.setCell(x: 3, y: 2, cell: .block(colorIndex: 2, pullDepth: 2))
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumExpandedStates = 1_000
        configuration.maximumDuration = 1
        let result = PuzzleSolvabilitySolver().solve(
            level: level,
            start: PlayerState(column: 3, depth: 2, elevation: 2, facing: .left),
            goal: LevelGoal(column: 2, depth: 1, elevation: 2),
            configuration: configuration
        )

        guard case .verifiedSolvable = result.status else {
            Issue.record("Expected verified intermediate-goal route, got \(result.termination)")
            return
        }
    }

    @Test func manholePairsValidateAndIncompletePairsDoNotPlaytest() {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)
        _ = draft.placePuzzleObject(.manhole, x: 0, y: 1, colorIndex: 3, resetDepth: 1)
        #expect(!draft.gadgetValidationIssues.isEmpty)
        #expect(!draft.canPlaytest)

        _ = draft.placePuzzleObject(.manhole, x: 2, y: 1, colorIndex: 3, resetDepth: 1)
        #expect(draft.level.manholes.count == 2)
        #expect(draft.gadgetValidationIssues.isEmpty)
    }

    @Test func pulloutAndResetSwitchAuthoringUsesAuthoritativeModels() {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)

        _ = draft.placePuzzleObject(.pulloutSwitch, x: 0, y: 1, colorIndex: 2, resetDepth: 1)
        _ = draft.placePuzzleObject(.resetSwitch, x: 3, y: 3, colorIndex: 0, resetDepth: 4)
        #expect(draft.level.pulloutSwitches.first?.colorIndex == 2)
        #expect(draft.level.resetSwitches.first?.depth == 4)
        #expect(draft.gadgetValidationIssues.isEmpty)
    }

    @Test func editorUndoRedoRestoresGadgetChanges() throws {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)
        var history = EditorChangeHistory()
        history.beginStroke(current: draft)
        _ = draft.placePuzzleObject(.resetSwitch, x: 3, y: 3, colorIndex: 0, resetDepth: 2)
        history.endStroke(current: draft)

        let undoResult = history.undo(current: draft)
        let undone = try #require(undoResult)
        #expect(undone.level.resetSwitches.isEmpty)
        let redoResult = history.redo(current: undone)
        let redone = try #require(redoResult)
        #expect(redone.level.resetSwitches.count == 1)
    }

    @Test func transformationsRejectMountedGadgetsWithoutCorruption() {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)
        _ = draft.placePuzzleObject(.pulloutSwitch, x: 0, y: 1, colorIndex: 2, resetDepth: 1)
        let original = draft
        let selection = EditorRegionSelection(cells: [GridCellPosition(x: 0, y: 1)], mode: .cell)

        guard case .failure(.invalidGadgetTransformation) = draft.applyAdvancedTransform(selection, operation: .horizontalFlip) else {
            Issue.record("Expected gadget transformation rejection")
            return
        }
        #expect(draft == original)
    }

    @Test func resizingMovesMountedObjectsWithTheirSupportingCells() {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)
        _ = draft.placePuzzleObject(.manhole, x: 0, y: 1, colorIndex: 3, resetDepth: 1)
        _ = draft.placePuzzleObject(.manhole, x: 2, y: 1, colorIndex: 3, resetDepth: 1)
        _ = draft.placePuzzleObject(.pulloutSwitch, x: 0, y: 2, colorIndex: 2, resetDepth: 1)

        let didResize = draft.resize(width: 5, height: 6)
        #expect(didResize)
        #expect(draft.goalRow == 3)
        #expect(Set(draft.level.manholes.map(\.row)) == [3])
        #expect(draft.level.pulloutSwitches.first?.row == 4)
    }

    @Test func nativeAndQRRoundTripsPreserveFlexibleGoalAndGadgets() throws {
        let saved = try #require(authoredSavedLevel())

        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        #expect(native.goalRow == 1)
        #expect(native.level == saved.level)

        let qr = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        #expect(qr.goalRow == 1)
        #expect(qr.level.manholes.count == 2)
        #expect(qr.level.pulloutSwitches.count == 1)
        #expect(qr.level.resetSwitches.count == 1)
    }

    @Test func oldSavedLevelJSONDefaultsGoalToTopRow() throws {
        let saved = SavedCustomLevel(id: UUID(), name: "Legacy", level: supportedLevel(), goalColumn: 1, savedAt: Date(timeIntervalSince1970: 0))
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        object.removeValue(forKey: "goalRow")

        let decoded = try JSONDecoder().decode(SavedCustomLevel.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.goalRow == 0)
    }

    private func authoredSavedLevel() -> SavedCustomLevel? {
        var draft = LevelEditorDraft(level: supportedLevel(), goalColumn: 1, goalRow: 1)
        _ = draft.placePuzzleObject(.manhole, x: 0, y: 1, colorIndex: 3, resetDepth: 1)
        _ = draft.placePuzzleObject(.manhole, x: 2, y: 1, colorIndex: 3, resetDepth: 1)
        _ = draft.placePuzzleObject(.pulloutSwitch, x: 0, y: 2, colorIndex: 2, resetDepth: 1)
        _ = draft.placePuzzleObject(.resetSwitch, x: 3, y: 3, colorIndex: 0, resetDepth: 2)
        guard draft.gadgetValidationIssues.isEmpty else { return nil }
        return SavedCustomLevel(id: UUID(), name: "CP59", level: draft.level, goalColumn: draft.goalColumn, goalRow: draft.goalRow, savedAt: Date())
    }

    private func supportedLevel() -> Level {
        var level = Level(width: 4, height: 4)
        level.setCell(x: 0, y: 1, cell: .block(colorIndex: 1))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 2))
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 3))
        level.setCell(x: 0, y: 2, cell: .block(colorIndex: 1))
        level.setCell(x: 3, y: 3, cell: .block(colorIndex: 4))
        return level
    }
}
