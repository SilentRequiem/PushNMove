import Foundation
import Testing
@testable import PushNMove

struct PuzzleIntelligenceTests {
    @Test
    func intentKeepsSubjectAndColorSeparate() throws {
        let fruit = PuzzleIntent(
            operation: .create,
            subjects: [PuzzleSubjectIntent(name: "fruit", color: "orange")],
            colors: [PuzzleColorAssignment(color: "orange", subjectName: "fruit")]
        )
        let cat = PuzzleIntent(
            operation: .create,
            subjects: [PuzzleSubjectIntent(name: "cat", color: "orange")],
            colors: [PuzzleColorAssignment(color: "orange", subjectName: "cat")]
        )
        #expect(try fruit.validated().subjects.first?.name == "fruit")
        #expect(try cat.validated().subjects.first?.name == "cat")
    }

    @Test
    func drawingPlanRasterizesDeterministically() throws {
        let plan = DrawingPlan(
            width: 8,
            height: 8,
            operations: [
                DrawingOperation(
                    kind: .rectangle,
                    points: [DrawingPoint(x: 0.25, y: 0.25), DrawingPoint(x: 0.75, y: 0.75)],
                    colorHex: "#FF8800",
                    filled: true,
                    layer: 0
                )
            ]
        )
        let first = try ProceduralArtworkRasterizer().rasterize(plan)
        let second = try ProceduralArtworkRasterizer().rasterize(plan)
        #expect(first == second)
        #expect(first.occupiedCount > 0)
        #expect(first.distinctColors.count == 1)
    }

    @Test
    func invalidPlansAreRejectedBeforeRasterization() {
        let plan = DrawingPlan(
            width: 8,
            height: 8,
            operations: [
                DrawingOperation(
                    kind: .line,
                    points: [DrawingPoint(x: -0.1, y: 0), DrawingPoint(x: 1, y: 1)],
                    colorHex: "#FFFFFF",
                    filled: false,
                    layer: 0
                )
            ]
        )
        #expect(throws: PuzzleIntentValidationError.self) {
            try ProceduralArtworkRasterizer().rasterize(plan)
        }
    }

    @Test
    func mockServiceRejectsEmptyArtworkPlans() async {
        let response = PuzzleIntent(
            operation: .create,
            subjects: [PuzzleSubjectIntent(name: "letter M", features: ["bold strokes"])],
            drawingPlan: DrawingPlan(width: 8, height: 8, operations: [], summary: "A block letter M")
        )
        await #expect(throws: PuzzleIntelligenceServiceError.self) {
            _ = try await MockPuzzleIntelligenceService(response: response).interpret("letter M")
        }
    }

    @Test
    func unavailableModelDoesNotSubstituteArtwork() async {
        let service = UnavailablePuzzleIntelligenceService(reason: "Apple Intelligence is unavailable")
        do {
            _ = try await service.interpret("a castle")
            Issue.record("Unavailable model unexpectedly returned a puzzle.")
        } catch let error as PuzzleIntelligenceServiceError {
            #expect(error == .unavailable("Apple Intelligence is unavailable"))
        } catch {
            Issue.record("Unexpected error type.")
        }
    }

    @Test
    func errorsExposePlayerSafeMessagesAndStages() {
        #expect(PuzzleIntelligenceServiceError.unavailable("Model is not ready").localizedDescription == "Model is not ready")
        #expect(PuzzleIntelligenceServiceError.stage(.drawingValidation, "bad point").localizedDescription == "Drawing validation: bad point")
    }

    @Test
    func numericRequestsRemainOriginalArtworkRequestsAtTheMatcherBoundary() {
        let matcher = TextSpriteMatcher()
        #expect(matcher.match("7").matchedWord == nil)
        #expect(matcher.match("Number 7").matchedWord == nil)
        #expect(matcher.match("Seven").matchedWord == nil)
        #expect(matcher.match("Letter M").matchedWord == nil)
        #expect(matcher.match("Picture number 7").matchedWord == "picture number 7")
    }

    @Test
    func glyphToolProducesNonEmptyGeneralPurposeArtwork() throws {
        let plan = try #require(GlyphArtworkTool().plan(for: "M", color: "purple"))
        let artwork = try ProceduralArtworkRasterizer().rasterize(plan)
        #expect(artwork.occupiedCount > 0)
        #expect(artwork.distinctColors == [TextColorParser.parse("purple")!])
    }

    @Test
    func semanticValidatorRejectsWrongShapeAndMissingColor() throws {
        let plan = DrawingPlan(width: 8, height: 8, operations: [DrawingOperation(
            kind: .line,
            points: [DrawingPoint(x: 0.1, y: 0.5), DrawingPoint(x: 0.9, y: 0.5)],
            colorHex: "#FF0000",
            filled: false,
            layer: 0
        )])
        let artwork = try ProceduralArtworkRasterizer().rasterize(plan)
        let result = SemanticArtworkValidator().validate(
            plan: plan,
            artwork: artwork,
            requirements: ArtworkSemanticRequirements(requiredColors: ["blue"], requiredShapeKinds: [.rectangle])
        )
        #expect(!result.passed)
        #expect(result.failures.count == 2)
    }
}
