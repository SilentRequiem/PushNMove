import Foundation

struct CurrentGameplaySnapshot: Equatable, Sendable {
    let level: Level
    let player: PlayerState
    let goal: LevelGoal
    let grabbedTarget: GridCellPosition?
    let fractionalPosition: Bool
    let fingerprint: String

    init(
        level: Level,
        player: PlayerState,
        goal: LevelGoal,
        grabbedTarget: GridCellPosition? = nil,
        fractionalPosition: Bool = false
    ) {
        self.level = level
        self.player = player
        self.goal = goal
        self.grabbedTarget = grabbedTarget
        self.fractionalPosition = fractionalPosition
        self.fingerprint = PuzzleImmutableDefinition(level: level, start: player, goal: goal).fingerprint
            + "-grabbed-(grabbedTarget?.x ?? -1)-(grabbedTarget?.y ?? -1)-fractional-(fractionalPosition)"
    }

    static func capture(from game: GameState, fractionalPosition: Bool = false) -> CurrentGameplaySnapshot? {
        guard let goal = game.goal else { return nil }
        let snapshot = game.simulationSnapshot()
        return CurrentGameplaySnapshot(
            level: snapshot.level,
            player: snapshot.player,
            goal: goal,
            grabbedTarget: snapshot.grabbedTarget,
            fractionalPosition: fractionalPosition
        )
    }
}

enum HintLevel: Int, CaseIterable, Identifiable, Sendable {
    case directional = 1
    case specific = 2
    case exact = 3
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .directional: "Directional"
        case .specific: "Specific"
        case .exact: "Exact next action"
        }
    }
}

struct PuzzleHint: Equatable, Identifiable, Sendable {
    let id: String
    let level: HintLevel
    let message: String
    let verifiedAction: SolverAction?
    let relevantCells: [GridCellPosition]
    let fingerprint: String
}

enum CurrentStateHintResult: Equatable, Sendable {
    case available(PuzzleHint, VerifiedPuzzleSolution)
    case unavailable(String)
    case noRoute(String)
}

struct CurrentStateHintAnalyzer: Sendable {
    func analyze(
        _ snapshot: CurrentGameplaySnapshot,
        level: HintLevel,
        configuration: PuzzleSearchConfiguration = PuzzleSearchPreset.quick.configuration
    ) -> CurrentStateHintResult {
        guard !snapshot.fractionalPosition else {
            return .unavailable("Hints are unavailable while the player is between grid states or airborne.")
        }
        let definition = PuzzleImmutableDefinition(
            level: snapshot.level,
            start: snapshot.player,
            goal: snapshot.goal
        )
        var configuration = configuration
        configuration.maximumExpandedStates = min(configuration.maximumExpandedStates, 25_000)
        let result = PuzzleSolvabilitySolver().solve(
            level: snapshot.level,
            start: snapshot.player,
            goal: snapshot.goal,
            configuration: configuration
        )
        guard case .verifiedSolvable(let solution) = result.status,
              let first = solution.steps.first else {
            return .noRoute("No verified route is available from the current state.")
        }
        let relevant = relevantCells(for: first.action, snapshot: snapshot)
        let message: String
        switch level {
        case .directional:
            message = directionalMessage(for: first.action)
        case .specific:
            message = specificMessage(for: first.action, snapshot: snapshot)
        case .exact:
            message = exactMessage(for: first.action, snapshot: snapshot)
        }
        let hint = PuzzleHint(
            id: "(snapshot.fingerprint)-(level.rawValue)-(first.index)",
            level: level,
            message: message,
            verifiedAction: level == .exact ? first.action : nil,
            relevantCells: relevant,
            fingerprint: snapshot.fingerprint
        )
        _ = definition
        return .available(hint, solution)
    }

    private func directionalMessage(for action: SolverAction) -> String {
        switch action {
        case .move(.left), .move(.right): "Try creating a path along the side of the puzzle."
        case .move(.up): "Try creating a platform near the wall."
        case .move(.down): "Try moving away from the wall to set up the next climb."
        case .jump: "Try reaching the next elevation."
        case .grab, .push, .pull: "Try manipulating the nearby block to extend the route."
        case .release: "Try releasing the block at the next useful position."
        }
    }

    private func specificMessage(for action: SolverAction, snapshot: CurrentGameplaySnapshot) -> String {
        switch action {
        case .move(let direction):
            "Move (direction.title.lowercased()) toward the next verified position."
        case .jump:
            "Use the ledge directly ahead to climb."
        case .grab, .push, .pull, .release:
            if let target = snapshot.grabbedTarget {
                "Consider the block at column (target.x + 1), row (target.y + 1)."
            } else {
                "Consider the block currently facing the player."
            }
        }
    }

    private func exactMessage(for action: SolverAction, snapshot: CurrentGameplaySnapshot) -> String {
        switch action {
        case .move(let direction): "Move (direction.title.lowercased())."
        case .jump: "Jump now."
        case .grab: "Face the block ahead and grab it."
        case .release: "Release the grabbed block."
        case .push: "Push the grabbed block forward."
        case .pull: "Pull the grabbed block toward you."
        }
    }

    private func relevantCells(for action: SolverAction, snapshot: CurrentGameplaySnapshot) -> [GridCellPosition] {
        if let target = snapshot.grabbedTarget { return [target] }
        switch action {
        case .move(let direction):
            let delta = direction.delta
            return [GridCellPosition(x: snapshot.player.column + delta.x, y: snapshot.player.elevation + delta.y)]
        default:
            return []
        }
    }
}

struct HintFingerprintCache<Value: Sendable>: Sendable {
    private var values: [String: Value] = [:]
    private(set) var lastFingerprint: String?

    mutating func value(for fingerprint: String) -> Value? {
        lastFingerprint = fingerprint
        return values[fingerprint]
    }

    mutating func insert(_ value: Value, for fingerprint: String) {
        values[fingerprint] = value
        lastFingerprint = fingerprint
    }

    mutating func invalidate() {
        values.removeAll()
        lastFingerprint = nil
    }
}

enum DifficultyRating: String, CaseIterable, Codable, Equatable, Identifiable, Sendable {
    case beginner, easy, medium, hard, expert, unrated
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct DifficultyMetrics: Equatable, Sendable {
    let actionCount: Int
    let pushPullActions: Int
    let independentGroups: Int
    let jumpActions: Int
    let gadgetInteractions: Int
    let elevationChanges: Int
    let expandedStates: Int
    let boardArea: Int
    let occupiedCells: Int
}

struct DifficultyEstimate: Equatable, Sendable {
    let rating: DifficultyRating
    let metrics: DifficultyMetrics
    let explanation: String
    let isEstimate: Bool
}

struct PuzzleDifficultyEstimator: Sendable {
    func estimate(
        level: Level,
        solution: VerifiedPuzzleSolution?,
        expandedStates: Int = 0
    ) -> DifficultyEstimate {
        guard let solution else {
            return DifficultyEstimate(
                rating: .unrated,
                metrics: DifficultyMetrics(actionCount: 0, pushPullActions: 0, independentGroups: level.visualRegions().count, jumpActions: 0, gadgetInteractions: 0, elevationChanges: 0, expandedStates: expandedStates, boardArea: level.width * level.height, occupiedCells: level.cells.filter(\.isOccupied).count),
                explanation: "Unrated because no verified solution is available.",
                isEstimate: true
            )
        }
        let actions = solution.steps.map(\.action)
        let pushes = actions.filter {
            if case .push = $0 { return true }
            if case .pull = $0 { return true }
            return false
        }.count
        let jumps = actions.filter { if case .jump = $0 { true } else { false } }.count
        let elevations = zip(solution.steps.dropFirst(), solution.steps).reduce(0) { total, pair in
            total + (pair.0.expectedState.elevation == pair.1.expectedState.elevation ? 0 : 1)
        }
        let groups = level.visualRegions().count
        let score = actions.count + pushes * 2 + jumps * 2 + groups * 2 + elevations * 2
        let rating: DifficultyRating
        switch score {
        case 0...12: rating = .beginner
        case 13...24: rating = .easy
        case 25...45: rating = .medium
        case 46...75: rating = .hard
        default: rating = .expert
        }
        var properties: [String] = []
        if pushes > 0 { properties.append("(pushes) block extension or retraction actions") }
        if jumps > 0 { properties.append("(jumps) jumps") }
        if elevations > 0 { properties.append("a climbing sequence") }
        if properties.isEmpty { properties.append("a short verified route with few special actions") }
        return DifficultyEstimate(
            rating: rating,
            metrics: DifficultyMetrics(
                actionCount: actions.count,
                pushPullActions: pushes,
                independentGroups: groups,
                jumpActions: jumps,
                gadgetInteractions: 0,
                elevationChanges: elevations,
                expandedStates: expandedStates,
                boardArea: level.width * level.height,
                occupiedCells: level.cells.filter(\.isOccupied).count
            ),
            explanation: "Estimated " + rating.title + " because it requires " + properties.joined(separator: ", ") + ".",
            isEstimate: true
        )
    }
}

private extension GridDirection {
    var title: String {
        switch self {
        case .up: "up"
        case .down: "down"
        case .left: "left"
        case .right: "right"
        }
    }

    var delta: (x: Int, y: Int) {
        switch self {
        case .up: (0, -1)
        case .down: (0, 1)
        case .left: (-1, 0)
        case .right: (1, 0)
        }
    }
}
