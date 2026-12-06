import Foundation

enum TextPuzzleGenerationMethod: String, Codable, Equatable, Sendable {
    case foundationModels
    case proceduralFallback

    var title: String {
        switch self {
        case .foundationModels: "Foundation Models-assisted Generation"
        case .proceduralFallback: "Procedural Text Generation"
        }
    }
}

enum TextPuzzleDifficulty: String, CaseIterable, Codable, Equatable, Identifiable, Sendable {
    case beginner, easy, medium, hard, expert
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct TextPuzzleDesign: Codable, Equatable, Sendable {
    var subject: String
    var title: String
    var description: String
    var boardWidth: Int
    var boardHeight: Int
    var difficulty: TextPuzzleDifficulty
    var primaryColors: [String]
    var secondaryColors: [String]
    var semanticFeatures: [String]
    var shapePrimitives: [String]
    var symmetry: String
    var visualFidelity: Double

    static let defaultWidth = 12
    static let defaultHeight = 12

    init(
        subject: String,
        title: String? = nil,
        description: String? = nil,
        boardWidth: Int = defaultWidth,
        boardHeight: Int = defaultHeight,
        difficulty: TextPuzzleDifficulty = .medium,
        primaryColors: [String] = [],
        secondaryColors: [String] = [],
        semanticFeatures: [String] = [],
        shapePrimitives: [String] = [],
        symmetry: String = "none",
        visualFidelity: Double = 0.8
    ) {
        self.subject = subject
        self.title = title ?? subject.capitalized
        self.description = description ?? subject
        self.boardWidth = boardWidth
        self.boardHeight = boardHeight
        self.difficulty = difficulty
        self.primaryColors = primaryColors
        self.secondaryColors = secondaryColors
        self.semanticFeatures = semanticFeatures
        self.shapePrimitives = shapePrimitives
        self.symmetry = symmetry
        self.visualFidelity = visualFidelity
    }
}

enum TextPuzzleDesignIssue: String, Equatable, Sendable {
    case emptySubject
    case unsupportedSubject
    case invalidDimensions
    case invalidColor
    case excessiveComplexity
    case invalidFidelity
}

struct TextPuzzleDesignValidator: Sendable {
    func validate(_ design: TextPuzzleDesign) -> [TextPuzzleDesignIssue] {
        var issues: [TextPuzzleDesignIssue] = []
        let subject = design.subject.trimmingCharacters(in: .whitespacesAndNewlines)
        if subject.isEmpty { issues.append(.emptySubject) }
        if SemanticConceptNormalizer.normalize(label: subject) == .unknown {
            issues.append(.unsupportedSubject)
        }
        if !(LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(design.boardWidth)
            || !(LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(design.boardHeight) {
            issues.append(.invalidDimensions)
        }
        let colors = design.primaryColors + design.secondaryColors
        if colors.contains(where: { TextColorParser.parse($0) == nil }) {
            issues.append(.invalidColor)
        }
        if design.semanticFeatures.count > 12 || design.shapePrimitives.count > 12 {
            issues.append(.excessiveComplexity)
        }
        if !(0...1).contains(design.visualFidelity) {
            issues.append(.invalidFidelity)
        }
        return Array(Set(issues)).sorted { $0.rawValue < $1.rawValue }
    }
}

enum TextColorParser {
    private static let names: [String: LevelColor] = [
        "black": LevelColor(red: 24, green: 24, blue: 28),
        "white": LevelColor(red: 245, green: 245, blue: 245),
        "gray": LevelColor(red: 139, green: 145, blue: 153),
        "grey": LevelColor(red: 139, green: 145, blue: 153),
        "red": LevelColor(red: 220, green: 62, blue: 65),
        "orange": LevelColor(red: 240, green: 125, blue: 45),
        "yellow": LevelColor(red: 239, green: 193, blue: 55),
        "green": LevelColor(red: 55, green: 164, blue: 92),
        "blue": LevelColor(red: 54, green: 118, blue: 210),
        "purple": LevelColor(red: 145, green: 83, blue: 190),
        "pink": LevelColor(red: 225, green: 105, blue: 165),
        "brown": LevelColor(red: 130, green: 83, blue: 48)
    ]

    static func parse(_ value: String) -> LevelColor? {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let named = names[normalized] { return named }
        return LevelColor.parse(hex: normalized)
    }

    static func colors(in text: String) -> [LevelColor] {
        let words = text.lowercased()
            .split { $0 == " " || $0 == "," || $0 == "." || $0 == "#" }
            .map(String.init)
        var colors: [LevelColor] = []
        for word in words {
            if let color = parse(word), !colors.contains(color) { colors.append(color) }
        }
        return colors
    }
}

struct TextPuzzlePromptParser: Sendable {
    func parse(_ prompt: String, width: Int = 12, height: Int = 12, difficulty: TextPuzzleDifficulty = .medium) -> TextPuzzleDesign {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let family = SemanticConceptNormalizer.normalize(label: trimmed)
        let subject = Self.subject(for: family, prompt: trimmed)
        let size = trimmed.lowercased().contains("large") ? (min(width + 2, LevelEditorDraft.maxWidth), min(height + 2, LevelEditorDraft.maxHeight))
            : trimmed.lowercased().contains("small") ? (max(width - 2, LevelEditorDraft.minWidth), max(height - 2, LevelEditorDraft.minHeight))
            : (width, height)
        let colors = TextColorParser.colors(in: trimmed)
        let features = ShapeFeatureCatalog.features(for: family)
        return TextPuzzleDesign(
            subject: subject,
            title: subject.capitalized,
            description: trimmed,
            boardWidth: size.0,
            boardHeight: size.1,
            difficulty: difficulty,
            primaryColors: colors.prefix(1).map(\.hex),
            secondaryColors: colors.dropFirst(1).map(\.hex),
            semanticFeatures: features,
            shapePrimitives: ["bounded grid", "connected groups"],
            symmetry: family == .wingedInsect ? "bilateral" : "none"
        )
    }

    private static func subject(for family: SemanticConceptFamily, prompt: String) -> String {
        switch family {
        case .flower: return "flower"
        case .cat: return "cat"
        case .dog: return "dog"
        case .wingedInsect: return "butterfly"
        case .fruit: return prompt.lowercased().contains("apple") ? "apple" : "fruit"
        case .bicycle: return "bicycle"
        case .mountain, .landscape: return prompt.lowercased().contains("lake") ? "landscape" : "mountain"
        case .unknown: return prompt
        }
    }
}

struct TextPuzzleGenerationResult: Equatable, Sendable {
    let design: TextPuzzleDesign
    let draft: LevelEditorDraft?
    let method: TextPuzzleGenerationMethod
    let structuralIssues: [TextPuzzleDesignIssue]
    let solvability: PuzzleSolvabilityStatus
    let explanation: String
    let variation: Int
}

struct TextPuzzleGenerator: Sendable {
    func generate(
        design: TextPuzzleDesign,
        method: TextPuzzleGenerationMethod = .proceduralFallback,
        variation: Int = 0
    ) -> TextPuzzleGenerationResult {
        let issues = TextPuzzleDesignValidator().validate(design)
        guard issues.isEmpty,
              let family = Optional(SemanticConceptNormalizer.normalize(label: design.subject)),
              family != .unknown else {
            return TextPuzzleGenerationResult(
                design: design, draft: nil, method: method, structuralIssues: issues.isEmpty ? [.unsupportedSubject] : issues,
                solvability: .notChecked, explanation: "Revise the prompt using a supported subject such as a flower, cat, butterfly, fruit, bicycle, mountain, or landscape.", variation: variation
            )
        }

        let colors = (design.primaryColors + design.secondaryColors).compactMap(TextColorParser.parse)
        let sourceColors = colors.isEmpty ? [LevelColor(red: 54, green: 118, blue: 210)] : colors
        let pixels = Array(repeating: ImagePixel(red: sourceColors[0].red, green: sourceColors[0].green, blue: sourceColors[0].blue, alpha: 255), count: design.boardWidth * design.boardHeight)
        let source = ImagePixelBuffer(width: design.boardWidth, height: design.boardHeight, pixels: pixels)
        let concept = RecognizedImageConcept(label: design.subject, confidence: 1, family: family, source: method.title)
        let generated = SemanticPuzzleGenerator().generate(
            concept: concept,
            source: source,
            settings: ImagePuzzleSettings(gridWidth: design.boardWidth, gridHeight: design.boardHeight),
            variationSeed: UInt64(max(0, variation))
        )
        let draft = generated.draft
        let game = draft.makeGame()
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumExpandedStates = 20_000
        let analysis = PuzzleSolvabilitySolver().solve(
            level: game.level, start: game.player, goal: game.goal!, configuration: configuration
        )
        return TextPuzzleGenerationResult(
            design: design,
            draft: draft,
            method: method,
            structuralIssues: [],
            solvability: analysis.status,
            explanation: analysis.status.isVerified ? "Generated artwork is structurally valid and independently verified." : "Generated artwork is editable, but solver verification was not completed.",
            variation: variation
        )
    }
}

private extension PuzzleSolvabilityStatus {
    var isVerified: Bool {
        if case .verifiedSolvable = self { return true }
        return false
    }
}
