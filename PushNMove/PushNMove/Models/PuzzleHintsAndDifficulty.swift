import Foundation

struct CurrentGameplaySnapshot: Equatable, Sendable {
    let level: Level
    let player: PlayerState
    let goal: LevelGoal
    let grabbedTarget: GridCellPosition?
    let fractionalPosition: Bool
    /// The level as it was when play began, for "restart" advice.
    let startingLevel: Level?
    let startingPlayer: PlayerState?
    let fingerprint: String

    init(
        level: Level,
        player: PlayerState,
        goal: LevelGoal,
        grabbedTarget: GridCellPosition? = nil,
        fractionalPosition: Bool = false,
        startingLevel: Level? = nil,
        startingPlayer: PlayerState? = nil
    ) {
        self.level = level
        self.player = player
        self.goal = goal
        self.grabbedTarget = grabbedTarget
        self.fractionalPosition = fractionalPosition
        self.startingLevel = startingLevel
        self.startingPlayer = startingPlayer
        self.fingerprint = PuzzleImmutableDefinition(level: level, start: player, goal: goal).fingerprint
            + "-grabbed-\(grabbedTarget?.x ?? -1)-\(grabbedTarget?.y ?? -1)-fractional-\(fractionalPosition)"
    }

    static func capture(from game: GameState, fractionalPosition: Bool = false) -> CurrentGameplaySnapshot? {
        guard let goal = game.goal else { return nil }
        let snapshot = game.simulationSnapshot()
        return CurrentGameplaySnapshot(
            level: snapshot.level,
            player: snapshot.player,
            goal: goal,
            grabbedTarget: snapshot.grabbedTarget,
            fractionalPosition: fractionalPosition,
            startingLevel: game.startingLevel,
            startingPlayer: game.startingPlayer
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
        // Big boards (generated picture puzzles) are out of the search's
        // reach and would only stall the hint panel; try their staircase
        // route first.
        if snapshot.level.width * snapshot.level.height >= 100,
           StaircaseRoutePlanner.route(
               level: snapshot.level, player: snapshot.player,
               grabbedTarget: snapshot.grabbedTarget, goal: snapshot.goal
           ) != nil {
            return hint(from: nil, snapshot: snapshot, level: level)
        }
        return hint(
            from: search(snapshot, configuration: configuration),
            snapshot: snapshot, level: level
        )
    }

    private func search(
        _ snapshot: CurrentGameplaySnapshot,
        configuration: PuzzleSearchConfiguration
    ) -> PuzzleSolvabilityResult {
        var configuration = configuration
        configuration.maximumExpandedStates = min(configuration.maximumExpandedStates, 25_000)
        return PuzzleSolvabilitySolver().solve(
            level: snapshot.level,
            start: snapshot.player,
            goal: snapshot.goal,
            configuration: configuration
        )
    }

    private func hint(
        from result: PuzzleSolvabilityResult?,
        snapshot: CurrentGameplaySnapshot,
        level: HintLevel
    ) -> CurrentStateHintResult {
        var staircase: StaircaseRoutePlanner.Route?
        let solution: VerifiedPuzzleSolution
        if case .verifiedSolvable(let found)? = result?.status, !found.steps.isEmpty {
            solution = found
        } else if let route = StaircaseRoutePlanner.route(
            level: snapshot.level,
            player: snapshot.player,
            grabbedTarget: snapshot.grabbedTarget,
            goal: snapshot.goal
        ) {
            // Large boards (generated picture puzzles) are too big for the
            // search, but they are built around one pull-out staircase.
            staircase = route
            solution = route.solution
        } else {
            if let startLevel = snapshot.startingLevel,
               let startPlayer = snapshot.startingPlayer,
               let fresh = StaircaseRoutePlanner.route(
                    level: startLevel, player: startPlayer,
                    grabbedTarget: nil, goal: snapshot.goal
               ) {
                return .noRoute(
                    "The flag can't be reached from here any more. Restart the level, then "
                    + fresh.summary
                )
            }
            return .noRoute("No verified route is available from the current state.")
        }
        guard let first = solution.steps.first else {
            return .noRoute("No verified route is available from the current state.")
        }
        let relevant = relevantCells(for: first.action, snapshot: snapshot)
        let message: String
        switch level {
        case .directional:
            message = staircase.map { "Build stairs: " + $0.summary }
                ?? directionalMessage(for: first.action)
        case .specific:
            message = specificMessage(for: first.action, snapshot: snapshot)
        case .exact:
            message = exactMessage(for: first.action, snapshot: snapshot)
        }
        let hint = PuzzleHint(
            id: "\(snapshot.fingerprint)-\(level.rawValue)-\(first.index)",
            level: level,
            message: message,
            verifiedAction: level == .exact ? first.action : nil,
            relevantCells: relevant,
            fingerprint: snapshot.fingerprint
        )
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
            "Move \(direction.title.lowercased()) toward the next verified position."
        case .jump:
            "Use the ledge directly ahead to climb."
        case .grab, .push, .pull, .release:
            if let target = snapshot.grabbedTarget {
                "Consider the block at column \(target.x + 1), row \(target.y + 1)."
            } else {
                "Consider the block currently facing the player."
            }
        }
    }

    private func exactMessage(for action: SolverAction, snapshot: CurrentGameplaySnapshot) -> String {
        switch action {
        case .move(let direction): "Move \(direction.title.lowercased())."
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

/// Finds the route a generated picture puzzle is built around: one pull-out
/// block in each column, each one row higher than the last, rising to the
/// flag. Every candidate route is replayed in the real game rules, so a
/// returned route always reaches the flag.
nonisolated enum StaircaseRoutePlanner {
    struct Route: Sendable {
        let solution: VerifiedPuzzleSolution
        /// One-based columns of the lowest and highest stair.
        let firstColumn: Int
        let lastColumn: Int

        var summary: String {
            "pull out one block in each column from column \(firstColumn) to column \(lastColumn), "
                + "each one row higher than the last, so they rise like stairs to the flag."
        }
    }

    static func route(
        level: Level,
        player: PlayerState,
        grabbedTarget: GridCellPosition?,
        goal: LevelGoal
    ) -> Route? {
        // Plans walk the floor on whole grid cells.
        guard player.elevation == 0, goal.elevation == level.height,
              goal.elevation <= level.height,
              player.preciseColumn == Float(player.column),
              player.preciseDepth == Float(player.depth) else { return nil }
        let definition = PuzzleImmutableDefinition(level: level, start: player, goal: goal)
        var best: Route?
        for direction in [1, -1] {
            guard let actions = actions(
                level: level, player: player, grabbed: grabbedTarget,
                goal: goal, direction: direction
            ) else { continue }
            let game = GameState(level: level, start: player, goal: goal)
            game.restoreSimulationSnapshot(GameSimulationSnapshot(
                level: level, player: player,
                grabbedTarget: grabbedTarget, reachedFlagByWalking: false
            ))
            var steps: [PuzzleSolutionStep] = []
            for (index, action) in actions.enumerated() {
                game.handle(action.playerAction)
                steps.append(PuzzleSolutionStep(
                    index: index + 1, action: action,
                    expectedState: definition.state(from: game)
                ))
                if game.isComplete { break }
            }
            guard game.isComplete else { continue }
            let stairs = goal.elevation
            let low = goal.column - direction * (stairs - 1)
            let route = Route(
                solution: VerifiedPuzzleSolution(steps: steps, gameplayMoveCount: game.moveCount),
                firstColumn: low + 1,
                lastColumn: goal.column + 1
            )
            if best == nil || steps.count < best!.solution.steps.count { best = route }
        }
        return best
    }

    private static func actions(
        level: Level,
        player: PlayerState,
        grabbed: GridCellPosition?,
        goal: LevelGoal,
        direction: Int
    ) -> [SolverAction]? {
        let height = level.height
        let stairs = goal.elevation
        // The stair stood on at elevation e is row height - e.
        let columns = (1...stairs).map { goal.column - direction * (stairs - $0) }
        guard columns.allSatisfy({ (0..<level.width).contains($0) }) else { return nil }

        var actions: [SolverAction] = []
        if grabbed != nil { actions.append(.release) }
        var column = player.column
        var depth = player.depth
        func walk(to target: Int) {
            while depth > 2 { actions.append(.move(.up)); depth -= 1 }
            while depth < 2 { actions.append(.move(.down)); depth += 1 }
            while column < target { actions.append(.move(.right)); column += 1 }
            while column > target { actions.append(.move(.left)); column -= 1 }
        }

        for (offset, stairColumn) in columns.enumerated() {
            let row = height - 1 - offset
            guard let top = level.cell(x: stairColumn, y: row), top.isOccupied else { return nil }
            if top.pullDepth > 0 { continue }   // already out
            let group = level.connectedGroup(atX: stairColumn, y: row)
            // Pull from the floor: prefer the floor cell under the stair.
            let floor = group.filter { $0.y == height - 1 }
                .min { abs($0.x - stairColumn) < abs($1.x - stairColumn) }
            guard let floor else { return nil }
            walk(to: floor.x)
            actions += [.move(.up), .grab, .pull, .release]
            depth = 2   // pulling steps the player back
        }
        walk(to: columns[0])
        actions += [.move(.up), .jump]
        let sideways: GridDirection = direction > 0 ? .right : .left
        for _ in 1..<columns.count {
            actions += [.move(sideways), .jump]
        }
        // The flag is collected by walking onto it.
        actions += [.move(.up), .move(.down)]
        return actions
    }
}
