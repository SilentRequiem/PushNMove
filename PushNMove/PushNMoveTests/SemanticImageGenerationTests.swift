import Foundation
import Testing
@testable import PushNMove

struct SemanticImageGenerationTests {
    private let source = ImagePixelBuffer(
        width: 12,
        height: 12,
        pixels: Array(repeating: ImagePixel(red: 220, green: 80, blue: 40, alpha: 255), count: 144)
    )

    @Test func normalizationPreservesFamiliesForRelatedLabels() {
        #expect(SemanticConceptNormalizer.normalize(label: "Monarch butterfly") == .wingedInsect)
        #expect(SemanticConceptNormalizer.normalize(label: "domestic tabby kitten") == .cat)
        #expect(SemanticConceptNormalizer.normalize(label: "alpine peak") == .mountain)
        #expect(SemanticConceptNormalizer.normalize(label: "unrecognized thing") == .unknown)
    }

    @Test func unknownConceptDoesNotClaimARecognizedFamily() {
        let concept = SemanticConceptNormalizer.concept(label: "unrecognized thing", confidence: nil, source: "test")
        #expect(concept.family == .unknown)
        #expect(concept.confidence == nil)
    }

    @Test func selectedConceptOverridesRecognitionFamily() {
        let recognized = SemanticConceptNormalizer.concept(label: "garden", confidence: 0.42, source: "mock")
        let selected = RecognizedImageConcept(label: "Butterfly", confidence: nil, family: .wingedInsect, source: "user", isUserProvided: true)
        #expect(recognized.family == .flower)
        #expect(selected.family == .wingedInsect)
        #expect(selected.isUserProvided)
    }

    @Test func flowerGenerationContainsSemanticFeaturesAndValidStructure() {
        let concept = RecognizedImageConcept(label: "sunflower", confidence: 0.91, family: .flower, source: "mock")
        let result = SemanticPuzzleGenerator().generate(concept: concept, source: source, settings: ImagePuzzleSettings(), variationSeed: 2)
        #expect(result.mode == .smart)
        #expect(result.semanticConcept == .flower)
        #expect(result.semanticFeatureSummary.contains("petals"))
        #expect(result.draft.canPlaytest)
        #expect(result.validation == .structurallyValidSolvabilityNotChecked)
        #expect(result.paletteIndices.allSatisfy { $0 < 5 })
    }

    @Test func variationSeedChangesSemanticCandidate() {
        let concept = RecognizedImageConcept(label: "flower", confidence: 0.7, family: .flower, source: "mock")
        let first = SemanticPuzzleGenerator().generate(concept: concept, source: source, settings: ImagePuzzleSettings(), variationSeed: 1)
        let second = SemanticPuzzleGenerator().generate(concept: concept, source: source, settings: ImagePuzzleSettings(), variationSeed: 2)
        #expect(first.draft != second.draft)
    }

    @Test func dimensionsRemainEditorCompatible() {
        var settings = ImagePuzzleSettings()
        settings.gridWidth = 16
        settings.gridHeight = 16
        let result = SemanticPuzzleGenerator().generate(
            concept: RecognizedImageConcept(label: "bicycle", confidence: 0.8, family: .bicycle, source: "mock"),
            source: source,
            settings: settings,
            variationSeed: 7
        )
        #expect(result.draft.level.width == 16)
        #expect(result.draft.level.height == 16)
        #expect(result.draft.canPlaytest)
    }

    @Test func pixelArtModeRemainsTheLegacyPipeline() {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .keep
        let result = ImagePuzzleGenerator().generate(from: source, settings: settings)
        #expect(result.mode == .pixelArt)
        #expect(result.semanticConcept == nil)
        #expect(result.occupiedCellCount == 64)
    }
}
