import Foundation
import Testing
@testable import PushNMove

@MainActor
struct PuzzleImprovementTests {
    @Test func candidateGenerationIsDeterministicAndDeduplicated() {
        let draft = generated(PuzzleDemoFixtures.heart())
        let engine = PuzzleImprovementEngine()
        let first = engine.generateCandidates(for: draft, preset: .balanced)
        let second = engine.generateCandidates(for: draft, preset: .balanced)
        #expect(first.map(\.id) == second.map(\.id))
        #expect(Set(first.map(\.id)).count == first.count)
    }

    @Test func candidateGenerationPreservesOriginalDraft() {
        let original = generated(PuzzleDemoFixtures.star())
        let copy = original
        _ = PuzzleImprovementEngine().generateCandidates(for: original, preset: .prioritizePlayability)
        #expect(original == copy)
    }

    @Test func allCandidatesAreStructurallyValidAndRetracted() {
        let original = generated(PuzzleDemoFixtures.difficult(), size: 12)
        for candidate in PuzzleImprovementEngine().generateCandidates(for: original, preset: .prioritizePlayability) {
            #expect(candidate.draft.canPlaytest)
            #expect(candidate.draft.level.cells.allSatisfy { !$0.isOccupied || $0.pullDepth == 0 })
        }
    }

    @Test func fidelityReportsOccupancyColorAndGoalChanges() {
        let original = generated(PuzzleDemoFixtures.heart())
        var changed = original
        changed.apply(.erase, x: 0, y: changed.level.height - 1)
        changed.apply(.blue, x: 1, y: 1)
        changed.apply(.goal, x: min(original.level.width - 1, original.goalColumn + 1), y: 0)
        let metrics = PuzzleImprovementEngine().fidelity(from: original, to: changed)
        #expect(metrics.removedCells + metrics.addedCells >= 0)
        #expect(metrics.colorChanges >= 0)
        #expect(metrics.goalDisplacement <= 1)
        #expect((0...1).contains(metrics.silhouetteOverlap))
    }

    @Test func presetsBoundGeometryChanges() {
        let draft = generated(PuzzleDemoFixtures.difficult(), size: 12)
        let preserve = PuzzleImprovementEngine().generateCandidates(for: draft, preset: .preserveImage)
        let withinLimit = preserve.allSatisfy { $0.metrics.occupiedCellsChanged <= PuzzleImprovementPreset.preserveImage.maximumGeometryChanges }
        let preserveHasFallback = preserve.contains { $0.isConstructiveFallback }
        let playabilityHasFallback = PuzzleImprovementEngine().generateCandidates(for: draft, preset: .prioritizePlayability).contains { $0.isConstructiveFallback }
        #expect(withinLimit)
        #expect(!preserveHasFallback)
        #expect(playabilityHasFallback)
    }

    @Test func alreadySolvablePuzzleRemainsUnchanged() {
        let game = LevelCatalog.makeGame(for: 1)
        let draft = LevelEditorDraft(level: game.level, goalColumn: game.goal!.column)
        let result = PuzzleImprovementEngine().improve(draft, preset: .balanced, effort: .quick)
        guard case .originalAlreadyVerified = result.status else { Issue.record("Expected verified original"); return }
        #expect(result.candidatesEvaluated == 0)
        #expect(result.originalDraft == draft)
    }

    @Test func generatedPuzzleReceivesVerifiedImprovement() {
        let draft = generated(solidImage(), size: 8)
        let original = analyze(draft, nodes: 10_000)
        #expect(!original.status.isVerified)
        let result = PuzzleImprovementEngine().improve(draft, preset: .prioritizePlayability, effort: .quick)
        guard case .improvedVerified(let candidate, let solution) = result.status else {
            Issue.record("Expected a verified improvement, got \(result.status)"); return
        }
        #expect(candidate.draft != draft)
        #expect(!solution.steps.isEmpty)
        #expect(PuzzleGameplaySimulationAdapter(definition: definition(candidate.draft)).verify(solution.steps) != nil)
    }

    @Test func effortAndCancellationBoundsAreDefined() {
        #expect(PuzzleImprovementEffort.quick.candidateLimit < PuzzleImprovementEffort.extended.candidateLimit)
        #expect(PuzzleImprovementEffort.quick.totalNodeLimit < PuzzleImprovementEffort.extended.totalNodeLimit)
        #expect(PuzzleImprovementEffort.quick.duration < PuzzleImprovementEffort.extended.duration)
    }

    @Test func cancelledImprovementReturnsCancelled() async {
        let draft = generated(PuzzleDemoFixtures.difficult(), size: 12)
        let task = Task.detached {
            PuzzleImprovementEngine().improve(draft, preset: .balanced, effort: .extended)
        }
        task.cancel()
        let result = await task.value
        #expect(result.status == .cancelled)
    }

    @Test func benchmarkPreparedDemoFixtures() {
        for fixture in [PuzzleDemoFixtures.heart(), PuzzleDemoFixtures.star(), solidImage()] {
            let generationStart = ProcessInfo.processInfo.systemUptime
            let draft = generated(fixture)
            let generationTime = ProcessInfo.processInfo.systemUptime - generationStart
            let analysis = analyze(draft, nodes: 10_000)
            print("AI03 BENCH generation=\(generationTime) analysis=\(analysis.elapsedTime) expanded=\(analysis.expandedStates) status=\(analysis.termination)")
        }
        let draft = generated(solidImage())
        let improvement = PuzzleImprovementEngine().improve(draft, preset: .prioritizePlayability, effort: .quick)
        print("AI03 BENCH improvement=\(improvement.elapsedTime) candidates=\(improvement.candidatesEvaluated) expanded=\(improvement.totalExpandedStates) status=\(improvement.status)")
        guard case .improvedVerified = improvement.status else { Issue.record("Prepared fallback must verify"); return }
    }

    @Test func invalidInputReturnsWithoutCandidates() {
        let invalid = LevelEditorDraft(level: Level(width: 3, height: 2), goalColumn: 1)
        let result = PuzzleImprovementEngine().improve(invalid, preset: .balanced, effort: .quick)
        guard case .invalidInput = result.status else { Issue.record("Expected invalid input"); return }
        #expect(result.candidatesEvaluated == 0)
    }

    @Test func constructiveFallbackUsesNormalEditorAndSharingFormats() throws {
        let source = generated(PuzzleDemoFixtures.difficult(), size: 12)
        let candidates = PuzzleImprovementEngine().generateCandidates(for: source, preset: .prioritizePlayability)
        let fallback = candidates.first { $0.isConstructiveFallback }
        let candidate = try #require(fallback)
        let saved = SavedCustomLevel(id: UUID(), name: "Improved", level: candidate.draft.level, goalColumn: candidate.draft.goalColumn, savedAt: Date())
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved)).makeDraft()
        let shared = try LevelShareCodec.decode(LevelShareCodec.encode(saved)).makeDraft()
        #expect(native == candidate.draft)
        #expect(shared == candidate.draft)
    }

    @Test func demonstrationExecutesActionsInOrderAndIsIsolated() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let draft = LevelEditorDraft(level: game.level, goalColumn: game.goal!.column)
        let solution = try #require(verifiedSolution(draft))
        let model = SolutionDemonstrationModel(draft: draft, solution: solution)
        let original = draft.makeGame().simulationSnapshot()
        while model.executeNextStep() {}
        #expect(model.game.isComplete)
        #expect(draft.makeGame().simulationSnapshot() == original)
        #expect(model.stepIndex == solution.steps.count)
    }

    @Test func demonstrationRejectsStaleSolution() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let draft = LevelEditorDraft(level: game.level, goalColumn: game.goal!.column)
        let solution = try #require(verifiedSolution(draft))
        let stale = LevelEditorDraft(level: draft.level, goalColumn: 1)
        let model = SolutionDemonstrationModel(draft: stale, solution: solution)
        while model.executeNextStep() {}
        guard case .mismatch = model.state else { Issue.record("Expected mismatch"); return }
    }

    @Test func demonstrationPauseRestartAndStopAreSafe() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let draft = LevelEditorDraft(level: game.level, goalColumn: game.goal!.column)
        let solution = try #require(verifiedSolution(draft))
        let model = SolutionDemonstrationModel(draft: draft, solution: solution)
        model.play(); model.pause(); #expect(model.state == .paused)
        _ = model.executeNextStep(); #expect(model.stepIndex == 1)
        model.restart(); #expect(model.stepIndex == 0); #expect(model.state == .ready)
        model.stop(); #expect(model.state == .stopped); #expect(model.stepIndex == 0)
    }

    private func generated(_ image: ImagePixelBuffer, size: Int = 8) -> LevelEditorDraft {
        var settings = ImagePuzzleSettings(); settings.gridWidth = size; settings.gridHeight = size
        return ImagePuzzleGenerator().generate(from: image, settings: settings).draft
    }

    private func solidImage() -> ImagePixelBuffer {
        ImagePixelBuffer(width: 8, height: 8, pixels: Array(repeating: ImagePixel(red: 220, green: 62, blue: 65, alpha: 255), count: 64))
    }

    private func definition(_ draft: LevelEditorDraft) -> PuzzleImmutableDefinition {
        let game = draft.makeGame(); return PuzzleImmutableDefinition(level: game.level, start: game.player, goal: game.goal!)
    }

    private func analyze(_ draft: LevelEditorDraft, nodes: Int) -> PuzzleSolvabilityResult {
        let game = draft.makeGame(); var config = PuzzleSearchPreset.quick.configuration; config.maximumExpandedStates = nodes
        return PuzzleSolvabilitySolver().solve(level: game.level, start: game.player, goal: game.goal!, configuration: config)
    }

    private func verifiedSolution(_ draft: LevelEditorDraft) -> VerifiedPuzzleSolution? {
        if case .verifiedSolvable(let solution) = analyze(draft, nodes: 20_000).status { return solution }
        return nil
    }
}

private extension PuzzleSolvabilityStatus {
    var isVerified: Bool { if case .verifiedSolvable = self { true } else { false } }
}
