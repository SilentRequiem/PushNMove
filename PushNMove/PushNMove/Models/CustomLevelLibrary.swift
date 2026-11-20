import Foundation
import Observation

struct SavedCustomLevel: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let level: Level
    let goalColumn: Int
    let savedAt: Date

    /// The creator's preferred display name and self-assigned challenge rating.
    let author: String
    let difficulty: Int
    let allowsRemix: Bool
    /// Imported puzzles honor the creator's remix setting in our editor.
    let isImported: Bool

    init(
        id: UUID,
        name: String,
        level: Level,
        goalColumn: Int,
        savedAt: Date,
        author: String = "Anonymous",
        difficulty: Int = 3,
        allowsRemix: Bool = true,
        isImported: Bool = false
    ) {
        self.id = id
        self.name = name
        self.level = level
        self.goalColumn = goalColumn
        self.savedAt = savedAt
        self.author = author
        self.difficulty = difficulty
        self.allowsRemix = allowsRemix
        self.isImported = isImported
    }

    // Existing saved puzzles predate author, rating, and remix preferences.
    // Decode them with safe defaults rather than discarding the user's levels.
    private enum CodingKeys: String, CodingKey {
        case id, name, level, goalColumn, savedAt
        case author, difficulty, allowsRemix, isImported
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        level = try values.decode(Level.self, forKey: .level)
        goalColumn = try values.decode(Int.self, forKey: .goalColumn)
        savedAt = try values.decode(Date.self, forKey: .savedAt)
        author = try values.decodeIfPresent(String.self, forKey: .author)
            ?? "Anonymous"
        difficulty = try values.decodeIfPresent(Int.self, forKey: .difficulty)
            ?? 3
        allowsRemix = try values.decodeIfPresent(Bool.self, forKey: .allowsRemix)
            ?? true
        isImported = try values.decodeIfPresent(Bool.self, forKey: .isImported)
            ?? false
    }

    var canEdit: Bool { !isImported || allowsRemix }

    var difficultyStars: String {
        String(repeating: "★", count: difficulty)
            + String(repeating: "☆", count: 5 - difficulty)
    }

    var isValid: Bool {
        guard (LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(level.width),
              (LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(level.height),
              level.cells.count == level.width * level.height,
              (0..<level.width).contains(goalColumn),
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name.count <= 60,
              !author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              author.count <= 40,
              (1...5).contains(difficulty) else {
            return false
        }

        return LevelEditorDraft(
            level: level,
            goalColumn: goalColumn
        ).canPlaytest
    }

    func makeDraft() -> LevelEditorDraft {
        LevelEditorDraft(level: level, goalColumn: goalColumn)
    }

    func makeGame() -> GameState {
        makeDraft().makeGame()
    }
}

@Observable
final class CustomLevelLibrary {
    private let defaults: UserDefaults
    private let storageKey = "PushNMove.customLevels.v1"

    private(set) var savedLevels: [SavedCustomLevel]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let stored = defaults.data(forKey: "PushNMove.customLevels.v1")
        let decoded = stored.flatMap {
            try? JSONDecoder().decode([SavedCustomLevel].self, from: $0)
        } ?? []

        savedLevels = decoded.filter(\.isValid)
    }

    @discardableResult
    func save(
        named name: String,
        draft: LevelEditorDraft,
        author: String = "Anonymous",
        difficulty: Int = 3,
        allowsRemix: Bool = true
    ) -> SavedCustomLevel? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let creator = author.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty,
              trimmed.count <= 60,
              !creator.isEmpty,
              creator.count <= 40,
              (1...5).contains(difficulty),
              draft.canPlaytest else {
            return nil
        }

        let entry = SavedCustomLevel(
            id: UUID(),
            name: trimmed,
            level: draft.level,
            goalColumn: draft.goalColumn,
            savedAt: Date(),
            author: creator,
            difficulty: difficulty,
            allowsRemix: allowsRemix
        )

        savedLevels.insert(entry, at: 0)
        persist()
        return entry
    }

    /// Imports a decoded level as a new copy. Remix settings are carried over
    /// when supplied by the sharing format.
    @discardableResult
    func importShared(_ shared: SavedCustomLevel) -> SavedCustomLevel? {
        guard shared.isValid,
              shared.name.utf8.count <= 90 else {
            return nil
        }

        let imported = SavedCustomLevel(
            id: UUID(),
            name: shared.name,
            level: shared.level,
            goalColumn: shared.goalColumn,
            savedAt: Date(),
            author: shared.author,
            difficulty: shared.difficulty,
            allowsRemix: shared.allowsRemix,
            isImported: true
        )

        savedLevels.insert(imported, at: 0)
        persist()
        return imported
    }

    func remove(id: UUID) {
        savedLevels.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(savedLevels) else {
            return
        }
        defaults.set(data, forKey: storageKey)
    }
}
