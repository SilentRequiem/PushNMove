import Foundation

struct PuzzleSolverBenchmark: Equatable, Sendable {
    let preset: PuzzleSearchPreset
    let expandedStates: Int
    let visitedStates: Int
    let elapsedTime: TimeInterval
    let termination: PuzzleSearchTermination
    let movementModel: SolverMovementModel

    static func run(level: Level, start: PlayerState, goal: LevelGoal, preset: PuzzleSearchPreset) -> PuzzleSolverBenchmark {
        let result = PuzzleSolvabilitySolver().solve(
            level: level,
            start: start,
            goal: goal,
            configuration: preset.configuration
        )
        return PuzzleSolverBenchmark(
            preset: preset,
            expandedStates: result.expandedStates,
            visitedStates: result.visitedStates,
            elapsedTime: result.elapsedTime,
            termination: result.termination,
            movementModel: result.movementModel
        )
    }
}

struct PuzzleSearchCache<Key: Hashable, Value>: Sendable where Key: Sendable, Value: Sendable {
    private var values: [Key: Value] = [:]
    private var insertionOrder: [Key] = []
    let maxEntries: Int

    init(maxEntries: Int = 32) {
        self.maxEntries = max(1, maxEntries)
    }

    mutating func value(for key: Key) -> Value? { values[key] }

    mutating func insert(_ value: Value, for key: Key) {
        if values[key] == nil {
            insertionOrder.append(key)
        }
        values[key] = value
        while insertionOrder.count > maxEntries {
            let evicted = insertionOrder.removeFirst()
            values.removeValue(forKey: evicted)
        }
    }

    mutating func removeAll() {
        values.removeAll()
        insertionOrder.removeAll()
    }

    var count: Int { values.count }
}
