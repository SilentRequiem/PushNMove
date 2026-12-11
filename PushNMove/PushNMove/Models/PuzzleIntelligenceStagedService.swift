import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable(description: "Compact interpretation of a puzzle artwork request.")
struct FoundationIntentResponseV2 {
    @Guide(description: "create, modify, recolor, explain, or clarify")
    var operation: String
    @Guide(description: "The main subject identity, without color adjectives.")
    var subject: String
    var additionalSubjects: [String]
    var attributes: [String]
    var colorAssignments: [String]
    var relationships: [String]
    var explicitRequirements: [String]
    var ambiguities: [String]
    var unsupportedRequirements: [String]
    var width: Int
    var height: Int
    var difficulty: String
    var goalPreference: String
    var allowedMechanics: [String]
    var artworkPreservation: String
    var condition: String
    var style: String
}

@available(iOS 26.0, *)
@Generable(description: "A bounded original artwork drawing plan.")
struct FoundationDrawingPlanResponseV2 {
    var width: Int
    var height: Int
    var operations: [FoundationDrawingOperationResponseV2]
    var summary: String
}

@available(iOS 26.0, *)
@Generable
struct FoundationDrawingOperationResponseV2 {
    @Guide(description: "rectangle, ellipse, line, polygon, or filledRegion")
    var kind: String
    @Guide(description: "Normalized canvas points. x and y must each be between 0 and 1.")
    var points: [FoundationDrawingPointResponseV2]
    @Guide(description: "Six-digit hexadecimal color such as #FF8800.")
    var colorHex: String
    var filled: Bool
    var layer: Int
}

@available(iOS 26.0, *)
@Generable
struct FoundationDrawingPointResponseV2 {
    var x: Double
    var y: Double
}

@available(iOS 26.0, *)
struct StagedAppleIntelligenceService: PuzzleIntelligenceService, Sendable {
    let availability: FoundationModelsAvailability
    private let maxCorrectionAttempts = 1

    init(preferredLanguage: String? = nil) {
        availability = FoundationModelsAvailability.current(
            preferredLanguage: preferredLanguage ?? Locale.preferredLanguages.first ?? "en"
        )
    }

    func interpret(_ request: String) async throws -> PuzzleIntent {
        guard availability.isAvailable else {
            throw PuzzleIntelligenceServiceError.unavailable(availability.summary)
        }
        try Task.checkCancellation()

        let intentResponse: FoundationIntentResponseV2
        do {
            let session = LanguageModelSession(instructions: """
                Interpret the user's request as a compact structured artwork intent.
                Preserve subject identity separately from color: for example, orange fruit
                means fruit with orange color, while orange cat means cat with orange color.
                Numbers and letters are valid original subjects. Do not select or name a
                preset. Keep explicit dimensions, goal, difficulty, mechanics, and preservation
                requirements. Put uncertainty or unsupported requirements in their fields.
                Do not plan drawing operations in this stage.
                """)
            intentResponse = try await session.respond(
                to: request,
                generating: FoundationIntentResponseV2.self
            ).content
        } catch is CancellationError {
            throw PuzzleIntelligenceServiceError.cancelled
        } catch {
            throw PuzzleIntelligenceServiceError.stage(.interpretation, error.localizedDescription)
        }

        let intent: PuzzleIntent
        do {
            intent = try convert(intentResponse, request: request).validated()
        } catch let error as PuzzleIntentValidationError {
            throw PuzzleIntelligenceServiceError.stage(.intentValidation, String(describing: error))
        } catch {
            throw PuzzleIntelligenceServiceError.stage(.responseConversion, error.localizedDescription)
        }

        var lastError: PuzzleIntelligenceServiceError?
        for attempt in 0...maxCorrectionAttempts {
            do {
                let plan = try await generatePlan(for: intent, request: request, correctionAttempt: attempt, previousError: lastError)
                var completed = intent
                completed.drawingPlan = plan
                do {
                    let validated = try completed.validated()
                    let artwork = try ProceduralArtworkRasterizer().rasterize(plan)
                    let requirements = ArtworkRequirementsFactory.make(from: validated)
                    let artworkValidation = SemanticArtworkValidator().validate(plan: plan, artwork: artwork, requirements: requirements)
                    guard artworkValidation.passed else {
                        lastError = .stage(.drawingValidation, artworkValidation.failures.joined(separator: " "))
                        continue
                    }
                    return validated
                } catch {
                    lastError = .stage(.drawingValidation, String(describing: error))
                }
            } catch let error as PuzzleIntelligenceServiceError {
                lastError = error
            } catch is CancellationError {
                throw PuzzleIntelligenceServiceError.cancelled
            } catch {
                lastError = .stage(.guidedGeneration, error.localizedDescription)
            }
        }
        throw lastError ?? .stage(.drawingValidation, "No valid drawing plan was returned.")
    }

    private func convert(_ value: FoundationIntentResponseV2, request: String) throws -> PuzzleIntent {
        let parsedAssignments = value.colorAssignments.compactMap { assignment -> PuzzleColorAssignment? in
            let tokens = assignment.split(separator: " ").map(String.init)
            guard let color = tokens.compactMap({ TextColorParser.parse($0)?.hex }).first else { return nil }
            let subject = tokens.filter { TextColorParser.parse($0) == nil }.joined(separator: " ")
            return PuzzleColorAssignment(color: color, subjectName: subject.isEmpty ? value.subject : subject)
        }
        let mainSubject = PuzzleSubjectIntent(
            name: value.subject.trimmingCharacters(in: .whitespacesAndNewlines),
            attributes: value.attributes,
            color: parsedAssignments.first?.color ?? value.colorAssignments.first,
            features: [],
            relationships: value.relationships
        )
        let additional = value.additionalSubjects.map {
            PuzzleSubjectIntent(name: $0, relationships: value.relationships)
        }
        let hasExplicitDimensions = value.explicitRequirements.contains {
            $0.localizedCaseInsensitiveContains("dimension") || $0.localizedCaseInsensitiveContains("size")
        } || request.range(of: #"\b\d{1,2}\s*(x|by)\s*\d{1,2}\b"#, options: .regularExpression) != nil
        let dimensions: PuzzleDimensions?
        if hasExplicitDimensions, (1...32).contains(value.width), (1...32).contains(value.height) {
            dimensions = PuzzleDimensions(width: value.width, height: value.height)
        } else if hasExplicitDimensions && (value.width != 0 || value.height != 0) {
            throw PuzzleIntentValidationError.invalidDimensions
        } else {
            dimensions = nil
        }
        return PuzzleIntent(
            operation: PuzzleIntentOperation(rawValue: value.operation.lowercased()) ?? .clarify,
            subjects: [mainSubject] + additional,
            colors: parsedAssignments,
            condition: value.condition.isEmpty ? nil : value.condition,
            style: value.style.isEmpty ? nil : value.style,
            dimensions: dimensions,
            difficulty: value.difficulty.isEmpty ? nil : value.difficulty,
            goalPreference: value.goalPreference.isEmpty ? nil : value.goalPreference,
            allowedMechanics: value.allowedMechanics,
            artworkPreservation: value.artworkPreservation.isEmpty ? nil : value.artworkPreservation,
            explicitRequirements: value.explicitRequirements,
            inferredDefaults: [],
            ambiguities: value.ambiguities,
            unsupportedRequirements: value.unsupportedRequirements,
            drawingPlan: nil
        )
    }

    private func generatePlan(
        for intent: PuzzleIntent,
        request: String,
        correctionAttempt: Int,
        previousError: PuzzleIntelligenceServiceError?
    ) async throws -> DrawingPlan {
        try Task.checkCancellation()
        let dimensions = intent.dimensions ?? PuzzleDimensions(width: 16, height: 16)
        let correction = correctionAttempt == 0
            ? ""
            : "The previous plan failed this independent validation: \(previousError?.localizedDescription ?? "unknown validation failure"). Correct that specific failure; do not replace the subject with a preset."
        let session = LanguageModelSession(tools: [ArtworkGeometryTool()], instructions: """
            Create an original low-resolution drawing plan for the validated subject intent.
            Canvas is width \(dimensions.width) by height \(dimensions.height).
            Coordinates are normalized: top-left is (0,0), bottom-right is (1,1).
            Use only rectangle, ellipse, line, polygon, and filledRegion operations.
            Every operation needs valid normalized points, a six-digit hexadecimal color, a
            nonnegative layer, and should be visually useful. Use large recognizable shapes,
            clear silhouettes, distinct color regions, and preserved negative spaces.
            Draw background or empty space only when explicitly requested. This is artwork only;
            do not claim that the resulting puzzle is solvable.
            Use the artworkGeometry tool for geometric primitives when it helps. Swift still
            validates the complete returned plan and rasterized result independently.
            Subject intent: \(intent.subjects.map(\.name).joined(separator: ", ")).
            Attributes: \(intent.subjects.flatMap(\.attributes).joined(separator: ", ")).
            Colors and relationships: \(intent.subjects.flatMap(\.relationships).joined(separator: ", ")).
            Original request: \(request).
            \(correction)
            """)
        let value: FoundationDrawingPlanResponseV2
        do {
            value = try await session.respond(
                to: "Return the bounded drawing plan now.",
                generating: FoundationDrawingPlanResponseV2.self
            ).content
        } catch is CancellationError {
            throw PuzzleIntelligenceServiceError.cancelled
        } catch {
            throw PuzzleIntelligenceServiceError.stage(.guidedGeneration, error.localizedDescription)
        }

        let plan = DrawingPlan(
            width: value.width,
            height: value.height,
            operations: try value.operations.map { operation in
                DrawingOperation(
                    kind: try drawingKind(operation.kind),
                    points: operation.points.map { DrawingPoint(x: $0.x, y: $0.y) },
                    colorHex: operation.colorHex,
                    filled: operation.filled,
                    layer: operation.layer
                )
            },
            summary: value.summary.isEmpty ? nil : value.summary
        )
        do {
            try plan.validate()
        } catch {
            throw PuzzleIntelligenceServiceError.stage(
                .drawingValidation,
                "Invalid operation in returned plan: \(String(describing: error))"
            )
        }
        return plan
    }

    private func drawingKind(_ rawValue: String) throws -> DrawingOperationKind {
        guard let kind = DrawingOperationKind(rawValue: rawValue.lowercased()) else {
            throw PuzzleIntelligenceServiceError.stage(.drawingValidation, "Unknown drawing operation '\(rawValue)'.")
        }
        return kind
    }
}
#endif
