import Foundation
import Testing
@testable import PushNMove

struct AI06HintsAndDifficultyTests {
    @Test func currentSnapshotIsImmutableAndCapturesRuleRelevantState() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let snapshot = try #require(CurrentGameplaySnapshot.capture(from: game))
        let copy = snapshot
        game.handle(.move(.left))
        #expect(snapshot == copy)
        #expect(snapshot.player.column != game.player.column)
        #expect(snapshot.fingerprint == copy.fingerprint)
    }

    @Test func fractionalStateReportsAnalysisUnavailable() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let snapshot = try #require(CurrentGameplaySnapshot.capture(from: game, fractionalPosition: true))
        let result = CurrentStateHintAnalyzer().analyze(snapshot, level: .directional)
        guard case .unavailable = result else { Issue.record("Expected unavailable hint"); return }
    }

    @Test func hintsAreProgressiveAndUseVerifiedActions() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let snapshot = try #require(CurrentGameplaySnapshot.capture(from: game))
        let analyzer = CurrentStateHintAnalyzer()
        let directional = analyzer.analyze(snapshot, level: .directional)
        let specific = analyzer.analyze(snapshot, level: .specific)
        let exact = analyzer.analyze(snapshot, level: .exact)
        guard case .available(let first, let solution) = exact else {
            Issue.record("Expected a verified hint route")
            return
        }
        #expect(first.verifiedAction != nil)
        #expect(!solution.steps.isEmpty)
        guard case .available(let broad, _) = directional,
              case .available(let detailed, _) = specific else {
            Issue.record("Expected all hint levels")
            return
        }
        #expect(broad.verifiedAction == nil)
        #expect(detailed.verifiedAction == nil)
    }

    @Test func hintFingerprintCacheInvalidatesOnReset() {
        var cache = HintFingerprintCache<String>()
        cache.insert("hint", for: "state-a")
        #expect(cache.value(for: "state-a") == "hint")
        cache.invalidate()
        #expect(cache.value(for: "state-a") == nil)
        #expect(cache.lastFingerprint == "state-a")
    }

    @Test func difficultyIsDeterministicAndExplained() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let solver = PuzzleSolvabilitySolver()
        let result = solver.solve(
            level: game.level,
            start: game.player,
            goal: try #require(game.goal),
            configuration: PuzzleSearchPreset.quick.configuration
        )
        guard case .verifiedSolvable(let solution) = result.status else {
            Issue.record("Expected a verified training solution")
            return
        }
        let estimator = PuzzleDifficultyEstimator()
        let first = estimator.estimate(level: game.level, solution: solution, expandedStates: result.expandedStates)
        let second = estimator.estimate(level: game.level, solution: solution, expandedStates: result.expandedStates)
        #expect(first == second)
        #expect(first.rating != .unrated)
        #expect(first.explanation.contains(first.rating.title))
        #expect(first.metrics.actionCount == solution.steps.count)
    }

    @Test func missingSolutionIsUnrated() {
        let game = LevelCatalog.makeGame(for: 1)
        let estimate = PuzzleDifficultyEstimator().estimate(level: game.level, solution: nil)
        #expect(estimate.rating == .unrated)
        #expect(estimate.explanation.contains("no verified solution"))
    }

    @Test func changedStateProducesDifferentFingerprint() throws {
        let game = LevelCatalog.makeGame(for: 1)
        let first = try #require(CurrentGameplaySnapshot.capture(from: game))
        game.handle(.move(.left))
        let second = try #require(CurrentGameplaySnapshot.capture(from: game))
        #expect(first.fingerprint != second.fingerprint)
    }
}
