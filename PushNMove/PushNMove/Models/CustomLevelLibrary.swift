import Foundation
import Observation

struct SavedCustomLevel: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let level: Level
    let goalColumn: Int
    let savedAt: Date

    var isValid: Bool {
        guard (LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(level.width),
              (LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(level.height),
              level.cells.count == level.width * level.height,
              (0..<level.width).contains(goalColumn) else {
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
            savedAt: Date()
        )

        savedLevels.insert(entry, at: 0)
        persist()
        return entry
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
