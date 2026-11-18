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

    private(set) var completedIDs: Set<Int>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let saved = defaults.array(
            forKey: "PushNMove.completedLevels.v1"
        ) as? [Int] ?? []

        let validIDs = Set(LevelCatalog.levels.map(\.id))

        completedIDs = Set(
            saved.filter { validIDs.contains($0) }
        )
    }

    var completedCount: Int {
        completedIDs.count
    }

    func isComplete(_ levelID: Int) -> Bool {
        completedIDs.contains(levelID)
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
}
