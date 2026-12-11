import Foundation
import Observation

struct SavedCustomLevel: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let level: Level
    let goalColumn: Int
    let goalRow: Int
    let savedAt: Date

    init(
        id: UUID,
        name: String,
        level: Level,
        goalColumn: Int,
        goalRow: Int = 0,
        savedAt: Date
    ) {
        self.id = id
        self.name = name
        self.level = level
        self.goalColumn = goalColumn
        self.goalRow = goalRow
        self.savedAt = savedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, level, goalColumn, goalRow, savedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        level = try container.decode(Level.self, forKey: .level)
        goalColumn = try container.decode(Int.self, forKey: .goalColumn)
        goalRow = try container.decodeIfPresent(Int.self, forKey: .goalRow) ?? 0
        savedAt = try container.decode(Date.self, forKey: .savedAt)
    }

    var isValid: Bool {
        guard (LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(level.width),
              (LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(level.height),
              level.cells.count == level.width * level.height,
              (0..<level.width).contains(goalColumn),
              (0..<level.height).contains(goalRow) else {
            return false
        }

        return LevelEditorDraft(
            level: level,
            goalColumn: goalColumn,
            goalRow: goalRow
        ).canPlaytest
    }

    func makeDraft() -> LevelEditorDraft {
        LevelEditorDraft(level: level, goalColumn: goalColumn, goalRow: goalRow)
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
    func save(named name: String, draft: LevelEditorDraft) -> SavedCustomLevel? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty,
              trimmed.count <= 60,
              draft.canPlaytest else {
            return nil
        }

        let entry = SavedCustomLevel(
            id: UUID(),
            name: trimmed,
            level: draft.level,
            goalColumn: draft.goalColumn,
            goalRow: draft.goalRow,
            savedAt: Date()
        )

        savedLevels.insert(entry, at: 0)
        persist()
        return entry
    }

    /// Imports a decoded level as a new local copy with its own ID.
    @discardableResult
    func importShared(_ shared: SavedCustomLevel) -> SavedCustomLevel? {
        guard shared.isValid,
              !shared.name.isEmpty,
              shared.name.count <= 60,
              shared.name.utf8.count <= 90 else {
            return nil
        }

        let imported = SavedCustomLevel(
            id: UUID(),
            name: shared.name,
            level: shared.level,
            goalColumn: shared.goalColumn,
            goalRow: shared.goalRow,
            savedAt: Date()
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
