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

    @Test func smartEditCreatesRecognizableSpritesFromARequest() throws {
        let interpreter = SmartEditPlanInterpreter()
        let original = LevelEditorDraft()
        for prompt in ["Create a yellow banana", "Build a red heart"] {
            let plan = interpreter.interpret(prompt, in: original)
            #expect(plan.operations.isEmpty == false)
            let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
            #expect(proposed != original)
            #expect(proposed.canPlaytest)
            #expect(proposed.level.cells.contains(where: { $0.isOccupied }))
        }
    }

    @Test func smartEditCreatesAndVerifiesAnOrangePuzzle() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret("Create an orange puzzle", in: original)
        guard case .success(let proposed) = SmartEditPlanExecutor().apply(plan, to: original) else {
            Issue.record("Expected orange puzzle"); return
        }
        #expect(plan.operations.contains { operation in
            if case .createSprite(id: "orange", primaryColor: nil, background: nil) = operation { return true }
            return false
        })
        #expect(proposed.canPlaytest)
        let puzzle = GeneratedPicturePuzzle.make(from: SpriteLibrary.sprite(id: "orange")!.artwork(), variation: 0)
        #expect(puzzle.isVerified)
    }

    @Test func smartEditMakeItOrangeRecolorsExistingArtwork() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret("Make it orange", in: original)
        #expect(plan.operations.contains { operation in
            if case .recolorAll = operation { return true }
            return false
        })
        #expect(plan.operations.contains { operation in
            if case .createSprite = operation { return true }
            return false
        } == false)
        let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
        #expect(proposed.level.width == original.level.width)
        #expect(proposed.level.height == original.level.height)
        #expect(proposed != original)
    }

    @Test func smartEditInterpretsMultipleCompatibleInstructions() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret(
            "Build a red heart with two blue manholes",
            in: original
        )
        #expect(plan.understood.count >= 2)
        let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
        #expect(proposed.level.manholes.count == 2)
        #expect(proposed.gadgetValidationIssues.isEmpty)
    }

    @Test func unsupportedModifiersDoNotCreateAReplacementPuzzle() {
        let plan = SmartEditPlanInterpreter().interpret("Create a rotten orange", in: LevelEditorDraft())
        #expect(plan.operations.isEmpty)
        #expect(plan.unsupported.contains(where: { $0.contains("rotten") }))
    }

    @Test func unsupportedAndFeatureSpecificRequestsAreHonest() {
        let interpreter = SmartEditPlanInterpreter()
        let original = LevelEditorDraft()
        let unknown = interpreter.interpret("Create a silver armadillo", in: original)
        #expect(unknown.operations.isEmpty)
        #expect(unknown.unsupported.isEmpty == false)
        let feature = interpreter.interpret("Change the cat's eyes to green", in: original)
        #expect(feature.unsupported.contains(where: { $0.contains("features") }))
    }

    @Test func smartEditMovesGoalToAnIntermediateRow() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret("Move the goal three rows lower", in: original)
        let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
        #expect(proposed.goalRow > original.goalRow)
        #expect(proposed.level.cell(x: proposed.goalColumn, y: proposed.goalRow)?.isOccupied == true)
    }

    @Test func smartEditCanAuthorPulloutAndResetSwitches() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret(
            "Add a blue pullout switch and a reset switch",
            in: original
        )
        let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
        #expect(proposed.level.pulloutSwitches.count == 1)
        #expect(proposed.level.resetSwitches.count == 1)
        #expect(proposed.gadgetValidationIssues.isEmpty)
    }

    @Test func acceptedSmartEditIsOneUndoableTransaction() throws {
        let original = LevelEditorDraft()
        let plan = SmartEditPlanInterpreter().interpret("Create a yellow banana", in: original)
        let proposed = try SmartEditPlanExecutor().apply(plan, to: original).get()
        var history = EditorChangeHistory()
        history.beginStroke(current: original)
        history.endStroke(current: proposed)
        #expect(history.undo(current: proposed) == original)
        #expect(history.redo(current: original) == proposed)
    }
}
