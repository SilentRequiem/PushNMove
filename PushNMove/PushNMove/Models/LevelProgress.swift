//
//  LevelProgress.swift
//  PushNMove
//
//  Created by Computer Science Swift on 11/18/26.
//



import Foundation
import Observation

@Observable
final class LevelProgress {

    private let defaults: UserDefaults
    private let storageKey = "PushNMove.completedLevels.v1"
    /// Version 2 counts one move per grid cell entered, jump, or block step.
    /// Version 1 scores used an inconsistent rule and are not carried over.
    static let bestStorageKey = "PushNMove.bestMoveCounts.v2"
    private var bestStorageKey: String { Self.bestStorageKey }

    private(set) var completedIDs: Set<Int>
    private(set) var bestMovesByLevel: [Int: Int]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let saved = defaults.array(
            forKey: "PushNMove.completedLevels.v1"
        ) as? [Int] ?? []

        let validIDs = Set(LevelCatalog.levels.map(\.id))

        completedIDs = Set(
            saved.filter { validIDs.contains($0) }
        )

        // Existing clear records remain valid without a best score.
        let storedBest = defaults.dictionary(
            forKey: Self.bestStorageKey
        ) ?? [:]
        var validBest: [Int: Int] = [:]
        for (key, value) in storedBest {
            guard let id = Int(key),
                  validIDs.contains(id),
                  let moves = value as? Int,
                  moves > 0 else { continue }
            validBest[id] = moves
        }
        bestMovesByLevel = validBest
    }

    var completedCount: Int {
        completedIDs.count
    }

    func isComplete(_ levelID: Int) -> Bool {
        completedIDs.contains(levelID)
    }

    func bestMoves(for levelID: Int) -> Int? {
        bestMovesByLevel[levelID]
    }

    func markComplete(_ levelID: Int) {
        guard LevelCatalog.levels.contains(
            where: { $0.id == levelID }
        ) else {
            return
        }

        let inserted = completedIDs.insert(levelID).inserted

        if inserted {
            defaults.set(
                completedIDs.sorted(),
                forKey: storageKey
            )
        }
    }

    func recordCompletion(levelID: Int, moves: Int) {
        guard LevelCatalog.levels.contains(
            where: { $0.id == levelID }
        ) else { return }

        markComplete(levelID)
        guard moves > 0 else { return }

        if let best = bestMovesByLevel[levelID], best <= moves {
            return
        }
        bestMovesByLevel[levelID] = moves
        let stored = Dictionary(uniqueKeysWithValues:
            bestMovesByLevel.map { (String($0.key), $0.value) }
        )
        defaults.set(stored, forKey: bestStorageKey)
    }
}
