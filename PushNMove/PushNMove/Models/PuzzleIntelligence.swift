import Foundation

enum PuzzleIntentOperation: String, Codable, CaseIterable, Sendable {
    case create
    case modify
    case recolor
    case explain
    case clarify
}

struct PuzzleSubjectIntent: Codable, Equatable, Sendable {
    var name: String
    var attributes: [String] = []
    var color: String?
    var features: [String] = []
    var relationships: [String] = []
}

struct PuzzleColorAssignment: Codable, Equatable, Sendable {
    var color: String
    var subjectName: String
}

struct PuzzleDimensions: Codable, Equatable, Sendable {
    var width: Int
    var height: Int
}

enum PuzzleIntentValidationError: Error, Equatable {
    case emptySubject
    case missingSubject
    case invalidDimensions
    case excessiveCollection
    case invalidDrawingPlan
}

struct PuzzleIntent: Codable, Equatable, Sendable {
    var operation: PuzzleIntentOperation
    var subjects: [PuzzleSubjectIntent]
    var colors: [PuzzleColorAssignment] = []
    var condition: String?
    var style: String?
    var dimensions: PuzzleDimensions?
    var difficulty: String?
    var goalPreference: String?
    var allowedMechanics: [String] = []
    var artworkPreservation: String?
    var explicitRequirements: [String] = []
    var inferredDefaults: [String] = []
    var ambiguities: [String] = []
    var unsupportedRequirements: [String] = []
    var drawingPlan: DrawingPlan?

    func validated() throws -> PuzzleIntent {
        if operation == .create && subjects.isEmpty {
            throw PuzzleIntentValidationError.missingSubject
        }
        if subjects.contains(where: { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            throw PuzzleIntentValidationError.emptySubject
        }
        if let dimensions, dimensions.width < 1 || dimensions.width > 32 || dimensions.height < 1 || dimensions.height > 32 {
            throw PuzzleIntentValidationError.invalidDimensions
        }
        let collections = [subjects.count, colors.count, allowedMechanics.count,
                           explicitRequirements.count, inferredDefaults.count,
                           ambiguities.count, unsupportedRequirements.count]
        if collections.contains(where: { $0 > 32 }) {
            throw PuzzleIntentValidationError.excessiveCollection
        }
        if let drawingPlan {
            do {
                try drawingPlan.validate()
            } catch {
                throw PuzzleIntentValidationError.invalidDrawingPlan
            }
        }
        return self
    }
}

struct DrawingPoint: Codable, Equatable, Sendable {
    var x: Double
    var y: Double

    nonisolated func validate() -> Bool {
        x.isFinite && y.isFinite && (0.0...1.0).contains(x) && (0.0...1.0).contains(y)
    }
}

enum DrawingOperationKind: String, Codable, CaseIterable, Sendable {
    case rectangle
    case ellipse
    case line
    case polygon
    case filledRegion
}

struct DrawingOperation: Codable, Equatable, Sendable {
    var kind: DrawingOperationKind
    var points: [DrawingPoint]
    var colorHex: String
    var filled: Bool
    var layer: Int

    nonisolated func validate() throws {
        let requiredPoints = kind == .line ? 2 : (kind == .polygon || kind == .filledRegion ? 3 : 2)
        guard points.count >= requiredPoints, points.count <= 32, points.allSatisfy({ $0.validate() }) else {
            throw PuzzleIntentValidationError.invalidDrawingPlan
        }
        guard LevelColor.parse(hex: colorHex) != nil, layer >= 0 else {
            throw PuzzleIntentValidationError.invalidDrawingPlan
        }
        let xs = points.map(\.x), ys = points.map(\.y)
        let hasWidth = (xs.max() ?? 0) > (xs.min() ?? 0)
        let hasHeight = (ys.max() ?? 0) > (ys.min() ?? 0)
        guard kind == .line ? (hasWidth || hasHeight) : (hasWidth && hasHeight) else {
            throw PuzzleIntentValidationError.invalidDrawingPlan
        }
    }
}

struct DrawingPlan: Codable, Equatable, Sendable {
    var width: Int
    var height: Int
    var operations: [DrawingOperation]
    var summary: String?

    nonisolated func validate() throws {
        guard (1...32).contains(width), (1...32).contains(height), !operations.isEmpty, operations.count <= 64 else {
            throw PuzzleIntentValidationError.invalidDrawingPlan
        }
        for operation in operations {
            try operation.validate()
        }
    }
}

enum PuzzleGenerationRoute: String, Codable, Sendable {
    case explicitPreset
    case deterministicGlyph
    case deterministicGeometry
    case imagePlayground
    case originalDrawing
    case photoConversion
    case referenceGuided
    case unavailable
}

struct IntelligenceDiagnostics: Equatable, Sendable {
    var originalRequest: String
    var understoodSubject: String
    var importantAttributes: [String]
    var enrichedArtworkPrompt: String
    var selectedGenerationMethod: PuzzleGenerationRoute
    var modelAvailability: String
    var gameplayConstraints: [String]
    var limitations: [String]
    var lastCompletedStage: String = ""
    var failedStage: String?
    var correctionAttempts: Int = 0
    var duration: TimeInterval = 0
    var drawingOperationCount: Int = 0
    var artworkOutcome: String = "Not attempted"
    var puzzleOutcome: String = "Not attempted"
    var explicitRequirements: [String] = []
    var inferredRequirements: [String] = []
    var toolCalls: [String] = []
    var validatedRequirements: [String] = []
    var unsupportedRequirements: [String] = []
}

protocol PuzzleIntelligenceService: Sendable {
    func interpret(_ request: String) async throws -> PuzzleIntent
}

enum PuzzleIntelligenceServiceStage: String, Codable, Sendable {
    case availability
    case interpretation
    case guidedGeneration
    case responseConversion
    case intentValidation
    case drawingValidation
    case rasterization
    case puzzleConstruction
    case cancellation
}

enum PuzzleIntelligenceServiceError: Error, Equatable, LocalizedError {
    case unavailable(String)
    case invalidResponse(String)
    case cancelled
    case stage(PuzzleIntelligenceServiceStage, String)

    var errorDescription: String? {
        switch self {
        case .unavailable(let message): return message
        case .invalidResponse(let message): return message
        case .cancelled: return "Generation was cancelled."
        case .stage(let stage, let message): return "\(stage.displayName): \(message)"
        }
    }
}

private extension PuzzleIntelligenceServiceStage {
    var displayName: String {
        switch self {
        case .availability: return "Model availability"
        case .interpretation: return "Request interpretation"
        case .guidedGeneration: return "Artwork planning"
        case .responseConversion: return "Response conversion"
        case .intentValidation: return "Intent validation"
        case .drawingValidation: return "Drawing validation"
        case .rasterization: return "Rasterization"
        case .puzzleConstruction: return "Puzzle construction"
        case .cancellation: return "Cancellation"
        }
    }
}

struct MockPuzzleIntelligenceService: PuzzleIntelligenceService, Sendable {
    var response: PuzzleIntent?
    var unavailableReason: String?

    func interpret(_ request: String) async throws -> PuzzleIntent {
        try Task.checkCancellation()
        if let unavailableReason {
            throw PuzzleIntelligenceServiceError.unavailable(unavailableReason)
        }
        guard let response else {
            throw PuzzleIntelligenceServiceError.invalidResponse("The mock returned no structured intent.")
        }
        do {
            return try response.validated()
        } catch {
            throw PuzzleIntelligenceServiceError.invalidResponse("The structured intent failed validation.")
        }
    }
}

struct ProceduralArtworkRasterizer: Sendable {
    func rasterize(_ plan: DrawingPlan) throws -> ArtworkGrid {
        try plan.validate()
        var grid = ArtworkGrid(width: plan.width, height: plan.height)
        for operation in plan.operations.sorted(by: { $0.layer < $1.layer }) {
            guard let color = LevelColor.parse(hex: operation.colorHex) else {
                throw PuzzleIntentValidationError.invalidDrawingPlan
            }
            switch operation.kind {
            case .rectangle:
                drawRectangle(operation.points, color: color, filled: operation.filled, in: &grid)
            case .ellipse:
                drawEllipse(operation.points, color: color, filled: operation.filled, in: &grid)
            case .line:
                drawLine(operation.points, color: color, in: &grid)
            case .polygon:
                drawPolygon(operation.points, color: color, filled: operation.filled, in: &grid)
            case .filledRegion:
                fillPolygon(operation.points, color: color, in: &grid)
            }
        }
        return grid
    }

    private func pixel(_ point: DrawingPoint, in grid: ArtworkGrid) -> (Int, Int) {
        let x = min(grid.width - 1, max(0, Int((point.x * Double(grid.width)).rounded(.down))))
        let y = min(grid.height - 1, max(0, Int((point.y * Double(grid.height)).rounded(.down))))
        return (x, y)
    }

    private func drawRectangle(_ points: [DrawingPoint], color: LevelColor, filled: Bool, in grid: inout ArtworkGrid) {
        let a = pixel(points[0], in: grid)
        let b = pixel(points[1], in: grid)
        for y in min(a.1, b.1)...max(a.1, b.1) {
            for x in min(a.0, b.0)...max(a.0, b.0) {
                if filled || x == min(a.0, b.0) || x == max(a.0, b.0) || y == min(a.1, b.1) || y == max(a.1, b.1) { grid[x, y] = color }
            }
        }
    }

    private func drawEllipse(_ points: [DrawingPoint], color: LevelColor, filled: Bool, in grid: inout ArtworkGrid) {
        let a = pixel(points[0], in: grid)
        let b = pixel(points[1], in: grid)
        let minX = min(a.0, b.0), maxX = max(a.0, b.0)
        let minY = min(a.1, b.1), maxY = max(a.1, b.1)
        let centerX = Double(minX + maxX) / 2.0
        let centerY = Double(minY + maxY) / 2.0
        let radiusX = max(0.5, Double(maxX - minX + 1) / 2.0)
        let radiusY = max(0.5, Double(maxY - minY + 1) / 2.0)
        for y in minY...maxY {
            for x in minX...maxX {
                let dx = (Double(x) + 0.5 - centerX) / radiusX
                let dy = (Double(y) + 0.5 - centerY) / radiusY
                let distance = dx * dx + dy * dy
                if distance <= 1.0 && (filled || distance >= 0.55) {
                    grid[x, y] = color
                }
            }
        }
    }

    private func drawLine(_ points: [DrawingPoint], color: LevelColor, in grid: inout ArtworkGrid) {
        let segments = zip(points, points.dropFirst())
        for (start, end) in segments {
            drawLineSegment(from: pixel(start, in: grid), to: pixel(end, in: grid), color: color, in: &grid)
        }
    }

    private func drawLineSegment(from start: (Int, Int), to end: (Int, Int), color: LevelColor, in grid: inout ArtworkGrid) {
        var (x0, y0) = start
        let (x1, y1) = end
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var error = dx + dy
        while true {
            grid[x0, y0] = color
            if x0 == x1 && y0 == y1 { break }
            let twice = 2 * error
            if twice >= dy { error += dy; x0 += sx }
            if twice <= dx { error += dx; y0 += sy }
        }
    }

    private func drawPolygon(_ points: [DrawingPoint], color: LevelColor, filled: Bool, in grid: inout ArtworkGrid) {
        if filled { fillPolygon(points, color: color, in: &grid) }
        let closedPoints = points + [points[0]]
        for (start, end) in zip(closedPoints, closedPoints.dropFirst()) {
            drawLineSegment(from: pixel(start, in: grid), to: pixel(end, in: grid), color: color, in: &grid)
        }
    }

    private func fillPolygon(_ points: [DrawingPoint], color: LevelColor, in grid: inout ArtworkGrid) {
        let vertices = points.map { pixel($0, in: grid) }
        for y in 0..<grid.height {
            for x in 0..<grid.width {
                let px = Double(x) + 0.5, py = Double(y) + 0.5
                var inside = false
                var j = vertices.count - 1
                for i in vertices.indices {
                    let yi = Double(vertices[i].1), yj = Double(vertices[j].1)
                    let crosses = (yi > py) != (yj > py)
                    if crosses {
                        let xi = Double(vertices[i].0), xj = Double(vertices[j].0)
                        let intersection = (xj - xi) * (py - yi) / (yj - yi) + xi
                        if px < intersection { inside.toggle() }
                    }
                    j = i
                }
                if inside { grid[x, y] = color }
            }
        }
    }
}

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable(description: "A structured puzzle request. Do not select a preset unless the user explicitly asks for one.")
struct FoundationPuzzleIntentResponse {
    @Guide(description: "create, modify, recolor, explain, or clarify")
    var operation: String
    @Guide(description: "The subject, preserving adjectives such as orange-colored separately from the subject identity.")
    var subject: String
    var attributes: [String]
    var features: [String]
    var color: String
    var condition: String
    var style: String
    var width: Int
    var height: Int
    var difficulty: String
    var goalPreference: String
    var allowedMechanics: [String]
    var artworkPreservation: String
    var explicitRequirements: [String]
    var inferredDefaults: [String]
    var ambiguities: [String]
    var unsupportedRequirements: [String]
    var drawingPlan: DrawingPlanResponse?
}

@available(iOS 26.0, *)
@Generable
struct DrawingPlanResponse {
    var width: Int
    var height: Int
    var operations: [DrawingOperationResponse]
    var summary: String
}

@available(iOS 26.0, *)
@Generable
struct DrawingOperationResponse {
    var kind: String
    var points: [DrawingPointResponse]
    var colorHex: String
    var filled: Bool
    var layer: Int
}

@available(iOS 26.0, *)
@Generable
struct DrawingPointResponse {
    var x: Double
    var y: Double
}

@available(iOS 26.0, *)
struct AppleIntelligencePuzzleIntelligenceService: PuzzleIntelligenceService, Sendable {
    let availability: FoundationModelsAvailability

    init(preferredLanguage: String? = nil) {
        availability = FoundationModelsAvailability.current(preferredLanguage: preferredLanguage ?? Locale.preferredLanguages.first ?? "en")
    }

    func interpret(_ request: String) async throws -> PuzzleIntent {
        guard availability.isAvailable else {
            throw PuzzleIntelligenceServiceError.unavailable(availability.summary)
        }
        try Task.checkCancellation()
        let session = LanguageModelSession(instructions: """
            Convert the user's request into a validated structured puzzle intent.
            Keep subject identity separate from color adjectives: an orange fruit is a fruit
            colored orange, while an orange cat is a cat colored orange.
            Do not silently substitute a known sprite. Use drawing primitives for simple
            geometric subjects, numbers, letters, and uncomplicated objects. Preserve explicit
            dimensions, goal, difficulty, mechanics, and artwork-preservation requirements.
            Put uncertainty or unsupported requests in ambiguities or unsupportedRequirements.
            Gameplay construction and solvability are evaluated separately by Swift.
            """)
        let response = try await session.respond(to: request, generating: FoundationPuzzleIntentResponse.self)
        try Task.checkCancellation()
        let value = response.content
        let operation = PuzzleIntentOperation(rawValue: value.operation.lowercased()) ?? .clarify
        let subject = PuzzleSubjectIntent(
            name: value.subject,
            attributes: value.attributes,
            color: value.color.isEmpty ? nil : value.color,
            features: value.features
        )
        let plan = try value.drawingPlan.map { plan in
            DrawingPlan(
                width: plan.width,
                height: plan.height,
                operations: try plan.operations.map { operation in
                    guard let kind = DrawingOperationKind(rawValue: operation.kind.lowercased()) else {
                        throw PuzzleIntelligenceServiceError.invalidResponse("Unknown drawing operation '\(operation.kind)'.")
                    }
                    return DrawingOperation(
                        kind: kind,
                        points: operation.points.map { DrawingPoint(x: $0.x, y: $0.y) },
                        colorHex: operation.colorHex,
                        filled: operation.filled,
                        layer: operation.layer
                    )
                },
                summary: plan.summary.isEmpty ? nil : plan.summary
            )
        }
        let intent = PuzzleIntent(
            operation: operation,
            subjects: [subject],
            condition: value.condition.isEmpty ? nil : value.condition,
            style: value.style.isEmpty ? nil : value.style,
            dimensions: value.width > 0 && value.height > 0 ? PuzzleDimensions(width: value.width, height: value.height) : nil,
            difficulty: value.difficulty.isEmpty ? nil : value.difficulty,
            goalPreference: value.goalPreference.isEmpty ? nil : value.goalPreference,
            allowedMechanics: value.allowedMechanics,
            artworkPreservation: value.artworkPreservation.isEmpty ? nil : value.artworkPreservation,
            explicitRequirements: value.explicitRequirements,
            inferredDefaults: value.inferredDefaults,
            ambiguities: value.ambiguities,
            unsupportedRequirements: value.unsupportedRequirements,
            drawingPlan: plan
        )
        do {
            return try intent.validated()
        } catch {
            throw PuzzleIntelligenceServiceError.invalidResponse("Apple Intelligence returned an invalid structured intent.")
        }
    }
}
#endif

struct UnavailablePuzzleIntelligenceService: PuzzleIntelligenceService, Sendable {
    var reason: String

    func interpret(_ request: String) async throws -> PuzzleIntent {
        throw PuzzleIntelligenceServiceError.unavailable(reason)
    }
}
