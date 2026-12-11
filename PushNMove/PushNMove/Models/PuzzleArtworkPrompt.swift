import Foundation

/// Builds the internal prompt sent to complex artwork generation APIs.
/// The user's original request remains available separately to diagnostics/UI.
enum PuzzleArtworkStylePreference: String, CaseIterable, Identifiable, Sendable {
    case illustration
    case anySupported

    var id: String { rawValue }
    var title: String {
        switch self {
        case .illustration: "Illustration"
        case .anySupported: "Any Supported Style"
        }
    }
}

struct PuzzleArtworkPromptOptions: Equatable, Sendable {
    var width: Int = 12
    var height: Int = 12
    var maximumColors: Int = 6
    var removeBackground = true

    var normalizedWidth: Int { min(max(width, 3), 16) }
    var normalizedHeight: Int { min(max(height, 2), 16) }
    var normalizedMaximumColors: Int { min(max(maximumColors, 2), 12) }
}

enum PuzzleArtworkPromptBuilder {
    static func make(userDescription: String, options: PuzzleArtworkPromptOptions) -> String {
        let description = userDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = """
        \(description), drawn as a flat 2D image made of \(options.normalizedWidth) by \(options.normalizedHeight) large square pixels. Maximum \(options.normalizedMaximumColors) solid colors. Large recognizable shapes and clearly defined color regions. Preserve all requested objects, colors, quantities, relationships and distinguishing features. No gradients, shadows or unnecessary details.
        """
        guard options.removeBackground, !explicitlyRequestsBackground(description) else {
            return template
        }
        return template + " Isolated on a plain, contrasting background with no additional scenery."
    }

    private static func explicitlyRequestsBackground(_ description: String) -> Bool {
        let words = Set(
            description.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )
        let backgroundTerms = [
            "background", "backdrop", "scenery", "landscape", "sky", "forest",
            "mountain", "room", "underwater", "sunset", "cloud", "behind"
        ]
        return backgroundTerms.contains(where: words.contains)
    }
}
