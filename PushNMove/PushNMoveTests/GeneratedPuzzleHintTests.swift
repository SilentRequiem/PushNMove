import Foundation
import Testing
@testable import PushNMove

/// The 16×12 "Orange" picture puzzle from device testing. The search gives
/// up on a board this size, which left Hint saying "No verified route".
struct GeneratedPuzzleHintTests {
    static let orangeCode = "PNM1:BRAMDwZPcmFuZ2UOSlNhd59rUltqQktZtbyM-tKF97BL44gn_7pW02YR7aZA3W8h7ZE02X8XABESIiIzMzJBEURCAAAzAkRVZXRQAAICBVZmdlUAMgIFZ3aFVQIyAlaZd4iIojICZ5m7d4aiMgJnu7u3xqIyAme7u73GojICB5mZzcaiMgIAeZfNxqIyAgAHx83GojICAAAAtGdVVw"

    static func orangeGame() throws -> GameState {
        let saved = try LevelShareCodec.decode(orangeCode)
        return LevelEditorDraft(level: saved.level, goalColumn: saved.goalColumn).makeGame()
    }

    @Test func bigGeneratedPuzzleGetsAVerifiedHintQuickly() throws {
        let game = try Self.orangeGame()
        let snapshot = try #require(CurrentGameplaySnapshot.capture(from: game))
        let started = Date()
        let result = CurrentStateHintAnalyzer().analyze(snapshot, level: .directional)
        #expect(Date().timeIntervalSince(started) < 1)
        guard case .available(let hint, let solution) = result else {
            Issue.record("Expected a hint, got \(result)")
            return
        }
        #expect(hint.message.contains("column 5 to column 16"))
        // The route really finishes the puzzle when played.
        let replay = try Self.orangeGame()
        for step in solution.steps { replay.handle(step.action.playerAction) }
        #expect(replay.isComplete)
    }

    @Test func aDeadEndSuggestsRestartingWithTheStaircase() throws {
        let game = try Self.orangeGame()
        // A position with no plan (stranded off the floor) on a board too
        // big to search: the hint should point back to the start.
        var stranded = game.player
        stranded.elevation = 1
        let snapshot = CurrentGameplaySnapshot(
            level: game.level,
            player: stranded,
            goal: try #require(game.goal),
            startingLevel: game.startingLevel,
            startingPlayer: game.startingPlayer
        )
        let result = CurrentStateHintAnalyzer().analyze(snapshot, level: .directional)
        guard case .noRoute(let message) = result else {
            Issue.record("Expected restart advice, got \(result)")
            return
        }
        #expect(message.contains("Restart the level"))
        #expect(message.contains("column 5 to column 16"))
    }
}
