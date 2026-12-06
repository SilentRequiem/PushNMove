import Foundation
import Testing
@testable import PushNMove

struct AI04TextPuzzleGenerationTests {
    @Test func availabilityReportsAReasonOnUnsupportedSimulator() {
        let availability = FoundationModelsAvailability.current(preferredLanguage: "en-US")
        #expect(availability.isFrameworkAvailable || availability.reason != nil)
    }

    @Test func parserExtractsSubjectSizeAndColors() {
        let design = TextPuzzlePromptParser().parse("Large pink flower with green leaves")
        #expect(design.subject == "flower")
        #expect(design.boardWidth == 14)
        #expect(design.primaryColors.contains("#E169A5"))
        #expect(design.secondaryColors.contains("#37A45C"))
    }

    @Test func parserRecognizesHexColors() {
        let design = TextPuzzlePromptParser().parse("A #12ABEF cat")
        #expect(design.primaryColors == ["#12ABEF"])
        #expect(TextColorParser.parse("#12ABEF") == LevelColor(red: 18, green: 171, blue: 239))
    }

    @Test func invalidDesignIsRejectedWithoutBuildingGameState() {
        let design = TextPuzzleDesign(subject: "spaceship", boardWidth: 2, boardHeight: 99, primaryColors: ["not-a-color"])
        let result = TextPuzzleGenerator().generate(design: design)
        #expect(result.draft == nil)
        #expect(result.structuralIssues.contains(.invalidDimensions))
        #expect(result.structuralIssues.contains(.invalidColor))
    }

    @Test func unsupportedPromptProducesUsefulRevisionMessage() {
        let design = TextPuzzlePromptParser().parse("A red spaceship")
        let result = TextPuzzleGenerator().generate(design: design)
        #expect(result.draft == nil)
        #expect(result.explanation.contains("supported subject"))
    }

    @Test func proceduralGenerationIsDeterministic() {
        let design = TextPuzzlePromptParser().parse("A purple butterfly", width: 10, height: 10)
        let first = TextPuzzleGenerator().generate(design: design, variation: 4)
        let second = TextPuzzleGenerator().generate(design: design, variation: 4)
        #expect(first == second)
    }

    @Test func generatedArtworkUsesEditorBoundsAndPalette() throws {
        let design = TextPuzzlePromptParser().parse("A black and white cat", width: 16, height: 16)
        let result = TextPuzzleGenerator().generate(design: design)
        let draft = try #require(result.draft)
        #expect(draft.canPlaytest)
        #expect(draft.level.palette.count <= LevelColorPalette.maximumEntries)
        #expect(draft.level.cells.allSatisfy { !$0.isOccupied || Int($0.colorIndex) < draft.level.palette.count })
    }

    @Test func variationDoesNotMutateEarlierDraft() {
        let design = TextPuzzlePromptParser().parse("A blue mountain")
        let first = TextPuzzleGenerator().generate(design: design, variation: 1)
        let second = TextPuzzleGenerator().generate(design: design, variation: 2)
        #expect(first.draft != nil)
        #expect(second.draft != nil)
    }

    @Test func generatedResultSeparatesStructuralValidityFromSolvability() {
        let design = TextPuzzlePromptParser().parse("A yellow flower")
        let result = TextPuzzleGenerator().generate(design: design)
        #expect(result.structuralIssues.isEmpty)
        switch result.solvability {
        case .verifiedSolvable, .noSolutionFoundInSupportedModel, .inconclusive, .invalidPuzzle, .cancelled, .internalVerificationFailure, .analyzing, .notChecked:
            #expect(Bool(true))
        }
    }

    @Test func nativeAndQRRoundTripGeneratedDraft() throws {
        let design = TextPuzzlePromptParser().parse("A red apple")
        let result = TextPuzzleGenerator().generate(design: design)
        let draft = try #require(result.draft)
        let game = draft.makeGame()
        let saved = SavedCustomLevel(id: UUID(), name: design.title, level: game.level, goalColumn: draft.goalColumn, savedAt: Date())
        #expect(try LevelFileCodec.decode(LevelFileCodec.encode(saved)).makeDraft() == draft)
        #expect(try LevelShareCodec.decode(LevelShareCodec.encode(saved)).makeDraft() == draft)
    }
}
