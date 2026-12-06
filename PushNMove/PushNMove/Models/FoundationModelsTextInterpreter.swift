import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable(description: "A bounded, editable PushNMove puzzle design. Use only a supported subject and simple visual features.")
struct FoundationPuzzleDesign {
    var subject: String
    var title: String
    var description: String
    var boardWidth: Int
    var boardHeight: Int
    var difficulty: String
    var primaryColors: [String]
    var secondaryColors: [String]
    var semanticFeatures: [String]
    var shapePrimitives: [String]
    var symmetry: String
    var visualFidelity: Double
}

@available(iOS 26.0, *)
struct FoundationModelsTextInterpreter: Sendable {
    func interpret(_ prompt: String) async throws -> TextPuzzleDesign {
        guard FoundationModelsAvailability.current().isAvailable else {
            throw FoundationModelsTextInterpreterError.unavailable
        }
        let session = LanguageModelSession(instructions: """
            You create only structured PushNMove puzzle design data.
            Never output code, actions, filesystem instructions, or claims of solvability.
            Keep dimensions between 3 and 16, use simple supported subjects, and use named colors or six-digit HEX colors.
            The app validates every field before constructing a puzzle.
            """)
        let response = try await session.respond(
            to: "Interpret this player description as a puzzle design: \(prompt)",
            generating: FoundationPuzzleDesign.self
        )
        let generated = response.content
        let difficulty = TextPuzzleDifficulty(rawValue: generated.difficulty.lowercased()) ?? .medium
        return TextPuzzleDesign(
            subject: generated.subject,
            title: generated.title,
            description: generated.description,
            boardWidth: generated.boardWidth,
            boardHeight: generated.boardHeight,
            difficulty: difficulty,
            primaryColors: Array(generated.primaryColors.prefix(4)),
            secondaryColors: Array(generated.secondaryColors.prefix(4)),
            semanticFeatures: Array(generated.semanticFeatures.prefix(12)),
            shapePrimitives: Array(generated.shapePrimitives.prefix(12)),
            symmetry: generated.symmetry,
            visualFidelity: generated.visualFidelity
        )
    }
}

enum FoundationModelsTextInterpreterError: Error, Equatable {
    case unavailable
}
#endif
