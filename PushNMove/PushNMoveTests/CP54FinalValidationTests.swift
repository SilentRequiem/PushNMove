import Foundation
import Testing
@testable import PushNMove

struct CP54FinalValidationTests {
    @Test @MainActor func restoreDefaultsCoversAccessibilityPreferences() {
        let defaults = UserDefaults(suiteName: "CP54FinalValidationTests.defaults")!
        defaults.removePersistentDomain(forName: "CP54FinalValidationTests.defaults")
        let preferences = ControlPreferences(defaults: defaults)

        preferences.nonColorIdentifiers = true

        preferences.restoreDefaults()

        #expect(preferences.nonColorIdentifiers == ControlPreferences.defaultNonColorIdentifiers)
    }

    @Test func progressMigrationIgnoresUnknownLevelsAndInvalidScores() {
        let defaults = UserDefaults(suiteName: "CP54FinalValidationTests.progress")!
        defaults.removePersistentDomain(forName: "CP54FinalValidationTests.progress")
        defaults.set([1, 999_999], forKey: "PushNMove.completedLevels.v1")
        defaults.set(["1": 12, "999999": 4, "3": 0], forKey: LevelProgress.bestStorageKey)

        let progress = LevelProgress(defaults: defaults)

        #expect(progress.isComplete(1))
        #expect(!progress.isComplete(999_999))
        #expect(progress.bestMoves(for: 1) == 12)
        #expect(progress.bestMoves(for: 3) == nil)
        #expect(progress.bestMoves(for: 999_999) == nil)
    }


}
