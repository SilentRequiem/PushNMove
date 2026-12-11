import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable(description: "The closest picture from a fixed list for a player's description.")
struct FoundationSpriteChoice {
    @Guide(description: "One id copied exactly from the list of available pictures.")
    var pictureID: String
    @Guide(description: "A simple color word for the main color (red, blue, green…), or an empty string.")
    var color: String
}

/// Optional helper on devices with Apple Intelligence: when the description
/// names nothing the keyword matcher knows ("a slice of watermelon"), the
/// on-device model picks the closest picture from the built-in list.
/// Everything still works without it.
@available(iOS 26.0, *)
struct FoundationModelsTextInterpreter: Sendable {
    func chooseSprite(for prompt: String) async throws -> TextSpriteMatcher.Match {
        guard FoundationModelsAvailability.current().isAvailable else {
            throw FoundationModelsTextInterpreterError.unavailable
        }
        let list = SpriteLibrary.all.map { "\($0.id) (\($0.name))" }.joined(separator: ", ")
        let session = LanguageModelSession(instructions: """
            You match a short description to the closest picture in a fixed list.
            Available pictures: \(list).
            Answer with one id from that list and, if the description names one, a color word.
            """)
        let response = try await session.respond(to: prompt, generating: FoundationSpriteChoice.self)
        let choice = response.content
        let id = choice.pictureID.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard SpriteLibrary.sprite(id: id) != nil else {
            throw FoundationModelsTextInterpreterError.unknownPicture
        }
        let colorName = choice.color.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let hex = TextSpriteMatcher.colorWords[colorName]
        return TextSpriteMatcher.Match(
            spriteID: id,
            primaryColor: hex.map(LevelColor.init(hex:)),
            colorName: hex == nil ? nil : colorName,
            matchedWord: nil
        )
    }
}
#endif

enum FoundationModelsTextInterpreterError: Error, Equatable {
    case unavailable
    case unknownPicture
}
