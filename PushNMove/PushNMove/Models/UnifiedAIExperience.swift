import Foundation

enum AIGenerationProvenance: String, Codable, Equatable, Sendable {
    case pixelArt
    case visionAssistedSmartGeneration
    case proceduralTextGeneration
    case foundationModelsAssistedGeneration
    case intelligentEditing

    var title: String {
        switch self {
        case .pixelArt: "Pixel Art"
        case .visionAssistedSmartGeneration: "Vision-assisted Smart Generation"
        case .proceduralTextGeneration: "Procedural Text Generation"
        case .foundationModelsAssistedGeneration: "Foundation Models-assisted Generation"
        case .intelligentEditing: "AI-assisted Editing"
        }
    }
}

enum UnifiedVerificationState: String, Codable, Equatable, Sendable {
    case verifiedSolvable
    case searchInProgress
    case searchLimitReached
    case noSolutionFound
    case invalidPuzzle
    case analysisUnavailable
    case cancelled
}

struct UnifiedAIRequest: Equatable, Sendable {
    let prompt: String
    let width: Int
    let height: Int
    let difficulty: TextPuzzleDifficulty
    let variation: Int

    init(
        prompt: String,
        width: Int = TextPuzzleDesign.defaultWidth,
        height: Int = TextPuzzleDesign.defaultHeight,
        difficulty: TextPuzzleDifficulty = .medium,
        variation: Int = 0
    ) {
        self.prompt = prompt
        self.width = width
        self.height = height
        self.difficulty = difficulty
        self.variation = variation
    }
}

struct UnifiedAIResult: Equatable, Sendable {
    let draft: LevelEditorDraft?
    let provenance: AIGenerationProvenance
    let verification: UnifiedVerificationState
    let difficulty: DifficultyEstimate?
    let message: String
}

struct UnifiedAIWorkflow: Sendable {
    func generateText(_ request: UnifiedAIRequest) -> UnifiedAIResult {
        let design = TextPuzzlePromptParser().parse(
            request.prompt,
            width: request.width,
            height: request.height,
            difficulty: request.difficulty
        )
        // The synchronous coordinator is intentionally deterministic. The UI's async path
        // invokes FoundationModelsTextInterpreter when the runtime reports availability.
        let method: TextPuzzleGenerationMethod = .proceduralFallback
        let provenance: AIGenerationProvenance = .proceduralTextGeneration
        let result = TextPuzzleGenerator().generate(
            design: design,
            method: method,
            variation: request.variation
        )
        guard let draft = result.draft else {
            return UnifiedAIResult(
                draft: nil,
                provenance: provenance,
                verification: .invalidPuzzle,
                difficulty: nil,
                message: result.explanation
            )
        }
        let verification = verificationState(for: result.solvability)
        let difficulty = verifiedDifficulty(for: draft, status: result.solvability)
        return UnifiedAIResult(
            draft: draft,
            provenance: provenance,
            verification: verification,
            difficulty: difficulty,
            message: result.explanation
        )
    }

    func edit(_ transaction: IntelligentEditTransaction, draft: LevelEditorDraft) -> UnifiedAIResult {
        let result = IntelligentPuzzleEditingEngine().candidate(for: transaction, original: draft)
        guard case .success(let candidate) = result else {
            return UnifiedAIResult(
                draft: nil,
                provenance: .intelligentEditing,
                verification: .invalidPuzzle,
                difficulty: nil,
                message: "The requested edit could not be validated."
            )
        }
        return UnifiedAIResult(
            draft: candidate.proposed,
            provenance: .intelligentEditing,
            verification: verificationState(for: candidate.solvability),
            difficulty: verifiedDifficulty(for: candidate.proposed, status: candidate.solvability),
            message: candidate.summary
        )
    }

    private func verificationState(for status: PuzzleSolvabilityStatus) -> UnifiedVerificationState {
        switch status {
        case .verifiedSolvable: .verifiedSolvable
        case .invalidPuzzle: .invalidPuzzle
        case .noSolutionFoundInSupportedModel: .noSolutionFound
        case .inconclusive: .searchLimitReached
        case .cancelled: .cancelled
        case .notChecked, .analyzing: .analysisUnavailable
        case .internalVerificationFailure: .analysisUnavailable
        }
    }

    private func verifiedDifficulty(
        for draft: LevelEditorDraft,
        status: PuzzleSolvabilityStatus
    ) -> DifficultyEstimate? {
        guard case .verifiedSolvable(let solution) = status else { return nil }
        return PuzzleDifficultyEstimator().estimate(
            level: draft.level,
            solution: solution
        )
    }
}

struct AIFeatureCompatibility: Equatable, Sendable {
    let feature: String
    let appleIntelligenceRequired: Bool
    let fallbackAvailable: Bool
    let notes: String
}

enum AICompatibilityMatrix {
    static let entries: [AIFeatureCompatibility] = [
        AIFeatureCompatibility(feature: "Text-to-puzzle", appleIntelligenceRequired: false, fallbackAvailable: true, notes: "Procedural concept parser and semantic generator"),
        AIFeatureCompatibility(feature: "Intelligent editing", appleIntelligenceRequired: false, fallbackAvailable: true, notes: "Typed operations and deterministic command parser"),
        AIFeatureCompatibility(feature: "Hints", appleIntelligenceRequired: false, fallbackAvailable: true, notes: "Authoritative local solver"),
        AIFeatureCompatibility(feature: "Difficulty estimate", appleIntelligenceRequired: false, fallbackAvailable: true, notes: "Deterministic local metrics"),
        AIFeatureCompatibility(feature: "Optional natural-language rewriting", appleIntelligenceRequired: true, fallbackAvailable: true, notes: "Verified facts remain deterministic when unavailable")
    ]
}

struct AIPerformanceMeasurement: Equatable, Sendable {
    let operation: String
    let elapsedTime: TimeInterval
    let deviceDescription: String
    let result: String
}
