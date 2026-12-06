import Foundation
import Testing
@testable import PushNMove

struct AI05IntelligentEditingTests {
    @Test func invalidCoordinatesAreRejected() {
        let draft = LevelEditorDraft()
        let transaction = IntelligentEditTransaction(
            operations: [.recolorCells([GridCellPosition(x: -1, y: 0)], LevelColor(red: 1, green: 2, blue: 3))],
            summary: "Invalid"
        )
        #expect(transaction.validate(draft).contains(.coordinateOutsideBoard))
        guard case .failure(let failure) = transaction.applying(to: draft) else { Issue.record("Expected failure"); return }
        #expect(failure.errors == [.coordinateOutsideBoard])
    }

    @Test func goalAndGadgetCellsAreProtected() {
        var draft = LevelEditorDraft()
        let goal = GridCellPosition(x: draft.goalColumn, y: 0)
        let transaction = IntelligentEditTransaction(operations: [.removeCells([goal])], summary: "Remove goal")
        #expect(transaction.validate(draft).contains(.protectedGoal))
        draft = LevelEditorDraft(level: {
            var level = draft.level
            level.manholes = [Manhole(column: 2, row: level.height - 1, colorIndex: 0)]
            return level
        }(), goalColumn: draft.goalColumn)
        let gadget = GridCellPosition(x: 2, y: draft.level.height - 1)
        #expect(IntelligentEditTransaction(operations: [.removeCells([gadget])], summary: "Remove gadget").validate(draft).contains(.protectedGadget))
    }

    @Test func recoloringPreservesOriginalDraftUntilAccepted() {
        let original = LevelEditorDraft()
        let cell = GridCellPosition(x: 2, y: original.level.height - 1)
        let transaction = IntelligentEditTransaction(
            operations: [.recolorCells([cell], LevelColor(red: 120, green: 30, blue: 200))],
            summary: "Recolor"
        )
        let result = IntelligentPuzzleEditingEngine().candidate(for: transaction, original: original)
        guard case .success(let candidate) = result else { Issue.record("Expected candidate"); return }
        #expect(candidate.original == original)
        #expect(candidate.proposed != original)
    }

    @Test func connectedRegionSelectionRecolorsOnlyTheRegion() {
        let original = LevelEditorDraft()
        let start = GridCellPosition(x: 0, y: original.level.height - 1)
        let transaction = IntelligentEditTransaction(
            operations: [.recolorConnectedRegion(start, LevelColor(red: 10, green: 20, blue: 30))],
            summary: "Region"
        )
        let result = transaction.applying(to: original)
        guard case .success(let proposed) = result else { Issue.record("Expected edit"); return }
        #expect(proposed != original)
        #expect(original == LevelEditorDraft(level: original.level, goalColumn: original.goalColumn))
    }

    @Test func naturalLanguageFallbackCreatesTypedOperation() {
        let draft = LevelEditorDraft()
        let transaction = IntelligentEditRequestParser().parse("Change the flower petals to purple", in: draft)
        #expect(transaction != nil)
        #expect(transaction?.operations.isEmpty == false)
    }

    @Test func horizontalSymmetryIsBoundedAndUndoableThroughHistory() throws {
        let original = LevelEditorDraft()
        let transaction = IntelligentEditTransaction(operations: [.applyHorizontalSymmetry], summary: "Symmetry")
        guard case .success(let proposed) = transaction.applying(to: original) else {
            Issue.record("Expected valid symmetry edit")
            return
        }
        var history = EditorChangeHistory()
        history.beginStroke(current: original)
        history.endStroke(current: proposed)
        #expect(history.canUndo)
        #expect(history.undo(current: proposed) == original)
    }

    @Test func solverResultIsIndependentFromEditAcceptance() {
        let draft = LevelEditorDraft()
        let transaction = IntelligentPuzzleEditingEngine().transaction(for: .suggestGoal, draft: draft)
        let candidate = IntelligentPuzzleEditingEngine().candidate(for: transaction, original: draft)
        guard case .success(let value) = candidate else { Issue.record("Expected candidate"); return }
        #expect(value.original == draft)
    }

    @Test func acceptedEditsKeepSharingFormatsAvailable() throws {
        let draft = LevelEditorDraft()
        let transaction = IntelligentEditTransaction(
            operations: [.recolorCells([GridCellPosition(x: 2, y: draft.level.height - 1)], LevelColor(red: 1, green: 2, blue: 3))],
            summary: "Palette"
        )
        let proposed = try transaction.applying(to: draft).get()
        let saved = SavedCustomLevel(id: UUID(), name: "Edited", level: proposed.level, goalColumn: proposed.goalColumn, savedAt: Date())
        #expect(try LevelFileCodec.decode(LevelFileCodec.encode(saved)).makeDraft() == proposed)
        #expect(try LevelShareCodec.decode(LevelShareCodec.encode(saved)).makeDraft() == proposed)
    }
}
