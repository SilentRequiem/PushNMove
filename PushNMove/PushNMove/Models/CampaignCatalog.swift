import Foundation

struct CampaignChapter: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let description: String
    let levelIDs: [Int]

    func isUnlocked(using progress: LevelProgress) -> Bool {
        guard let index = CampaignCatalog.chapters.firstIndex(where: { $0.id == id }) else { return false }
        guard index > 0 else { return true }
        return CampaignCatalog.chapters[index - 1].levelIDs.allSatisfy { progress.isComplete($0) }
    }

    var completedCountKey: String { id }
}

enum CampaignCatalog {
    static let chapters: [CampaignChapter] = [
        CampaignChapter(id: "first-steps", title: "First Steps", description: "Movement, grabbing, pulling, and the first climb.", levelIDs: [1, 2, 3]),
        CampaignChapter(id: "around-the-corner", title: "Around the Corner", description: "Side interactions and connected platform routes.", levelIDs: [47, 48, 49, 50, 51]),
        CampaignChapter(id: "hidden-passages", title: "Hidden Passages", description: "Paired manholes and portal routes.", levelIDs: [32, 33, 34, 35, 36]),
        CampaignChapter(id: "switch-it-up", title: "Switch It Up", description: "Pullout switches and atomic extensions.", levelIDs: [37, 38, 39, 40, 41]),
        CampaignChapter(id: "back-to-zero", title: "Back to Zero", description: "Reset switches and recovery routes.", levelIDs: [42, 43, 44, 45, 46])
    ]

    static let requiredLevelIDs = chapters.first?.levelIDs ?? []

    static func chapter(for levelID: Int) -> CampaignChapter? {
        chapters.first { $0.levelIDs.contains(levelID) }
    }

    static func entry(for levelID: Int) -> TrainingLevel? {
        LevelCatalog.levels.first { $0.id == levelID }
    }

    static func isAvailable(_ levelID: Int, progress: LevelProgress) -> Bool {
        guard let chapter = chapter(for: levelID), chapter.isUnlocked(using: progress) else { return false }
        guard let index = chapter.levelIDs.firstIndex(of: levelID) else { return false }
        return index == 0 || chapter.levelIDs[..<index].allSatisfy(progress.isComplete)
    }

    static func nextAvailable(after levelID: Int, progress: LevelProgress) -> Int? {
        let ordered = chapters.flatMap(\.levelIDs)
        guard let index = ordered.firstIndex(of: levelID) else { return ordered.first }
        return ordered.dropFirst(index + 1).first { isAvailable($0, progress: progress) }
    }
}
