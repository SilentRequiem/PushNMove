import Foundation
import Testing
@testable import PushNMove

struct AI07UnifiedAIExperienceTests {
    @Test func unifiedTextWorkflowProducesLabeledEditableResult() {
        let started = ProcessInfo.processInfo.systemUptime
        let result = UnifiedAIWorkflow().generateText(
            UnifiedAIRequest(prompt: "A purple butterfly with blue wings", variation: 2)
        )
        let elapsed = ProcessInfo.processInfo.systemUptime - started
        #expect(result.draft != nil)
        #expect(result.provenance == .proceduralTextGeneration || result.provenance == .foundationModelsAssistedGeneration)
        #expect(result.verification != .invalidPuzzle)
        print("AI07 BENCH textGeneration=\(elapsed) provenance=\(result.provenance.rawValue) verification=\(result.verification)")
    }

    @Test func unifiedEditWorkflowKeepsVerificationSeparateFromArtwork() {
        let draft = LevelEditorDraft()
        let cell = GridCellPosition(x: 2, y: draft.level.height - 1)
        let transaction = IntelligentEditTransaction(
            operations: [.recolorCells([cell], LevelColor(red: 14, green: 44, blue: 220))],
            summary: "Change the selected region to blue."
        )
        let result = UnifiedAIWorkflow().edit(transaction, draft: draft)
        #expect(result.draft != nil)
        #expect(result.provenance == .intelligentEditing)
        #expect(result.message.contains("blue"))
    }

    @Test func unifiedWorkflowDoesNotClaimUnsupportedPrompt() {
        let result = UnifiedAIWorkflow().generateText(UnifiedAIRequest(prompt: "A red spaceship"))
        #expect(result.draft == nil)
        #expect(result.verification == .invalidPuzzle)
    }

    @Test func imageWorkflowRetainsSemanticRecognitionAndRGBPalette() {
        let source = ImagePixelBuffer(
            width: 12,
            height: 12,
            pixels: Array(repeating: ImagePixel(red: 220, green: 80, blue: 140, alpha: 255), count: 144)
        )
        let concept = RecognizedImageConcept(label: "flower", confidence: 0.9, family: .flower, source: "AI07 test")
        let result = SemanticPuzzleGenerator().generate(
            concept: concept,
            source: source,
            settings: ImagePuzzleSettings(),
            variationSeed: 3
        )
        #expect(result.semanticConcept == .flower)
        #expect(result.draft.level.palette.contains(LevelColor(red: 220, green: 80, blue: 140)))
        #expect(result.draft.canPlaytest)
    }

    @Test func unifiedResultRoundTripsThroughNativeAndQRSharing() throws {
        let result = UnifiedAIWorkflow().generateText(UnifiedAIRequest(prompt: "A green apple"))
        let draft = try #require(result.draft)
        let saved = SavedCustomLevel(id: UUID(), name: "Unified", level: draft.level, goalColumn: draft.goalColumn, savedAt: Date())
        #expect(try LevelFileCodec.decode(LevelFileCodec.encode(saved)).makeDraft() == draft)
        #expect(try LevelShareCodec.decode(LevelShareCodec.encode(saved)).makeDraft() == draft)
    }

    @Test func compatibilityMatrixKeepsLocalFallbacksAvailable() {
        #expect(!AICompatibilityMatrix.entries.isEmpty)
        #expect(AICompatibilityMatrix.entries.allSatisfy { !$0.appleIntelligenceRequired || $0.fallbackAvailable })
        #expect(AICompatibilityMatrix.entries.contains { $0.feature == "Hints" && !$0.appleIntelligenceRequired })
    }

    @Test func gameplayAssistanceDoesNotMutatePlayerProgress() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let before = game.simulationSnapshot()
        let snapshot = try #require(CurrentGameplaySnapshot.capture(from: game))
        _ = CurrentStateHintAnalyzer().analyze(snapshot, level: .directional)
        let after = game.simulationSnapshot()
        #expect(before == after)
    }

    @Test func verifiedDifficultyIsDisplayedAsDerivedMetadata() {
        let result = UnifiedAIWorkflow().generateText(UnifiedAIRequest(prompt: "A blue mountain"))
        if result.verification == .verifiedSolvable {
            #expect(result.difficulty?.isEstimate == true)
        } else {
            #expect(result.difficulty == nil)
        }
    }
}
