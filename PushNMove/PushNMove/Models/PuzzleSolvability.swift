import Foundation

nonisolated struct GameSimulationSnapshot: Equatable, Sendable {
    let level: Level
    let player: PlayerState
    let grabbedTarget: GridCellPosition?
    let reachedFlagByWalking: Bool
}

nonisolated enum SolverMovementModel: String, Sendable {
    case classicCardinalV1

    var description: String {
        "Classic cardinal movement, turning, discrete jumping, grabbing, pushing, pulling, releasing, and contextual gadgets"
    }
}

nonisolated enum SolverAction: Hashable, Sendable, Codable, Identifiable {
    case move(GridDirection)
    case jump
    case grab
    case release
    case push
    case pull

    var id: String { instruction }

    var playerAction: PlayerAction {
        switch self {
        case .move(let direction): .move(direction)
        case .jump: .jump
        case .grab: .grab
        case .release: .releaseGrab
        case .push: .push
        case .pull: .pull
        }
    }

    var instruction: String {
        switch self {
        case .move(.up): "Move toward the wall"
        case .move(.down): "Move away from the wall"
        case .move(.left): "Move left"
        case .move(.right): "Move right"
        case .jump: "Jump"
        case .grab: "Grab the facing block"
        case .release: "Release the block"
        case .push: "Push the grabbed block"
        case .pull: "Pull the grabbed block"
        }
    }
}

nonisolated struct PuzzleSolverState: Hashable, Sendable {
    let column: Int
    let depth: Int
    let elevation: Int
    let facing: GridDirection
    let grabbedCellIndex: Int?
    let grabFace: BlockContactFace?
    let groupDepths: [UInt8]
    let reachedRaisedFlagByWalking: Bool
    let isComplete: Bool
}

nonisolated struct PuzzleImmutableDefinition: Sendable {
    let baseLevel: Level
    let initialPlayer: PlayerState
    let goal: LevelGoal
    let groups: [[Int]]
    let cellGroupIndices: [Int?]
    let fingerprint: String

    init(level: Level, start: PlayerState, goal: LevelGoal) {
        baseLevel = level
        initialPlayer = start
        self.goal = goal
        var foundGroups: [[Int]] = []
        var membership = Array<Int?>(repeating: nil, count: level.cells.count)
        for index in level.cells.indices where level.cells[index].isOccupied && membership[index] == nil {
            let positions = level.connectedGroup(atX: index % level.width, y: index / level.width)
            let indices = positions.compactMap { level.index(x: $0.x, y: $0.y) }.sorted()
            let groupIndex = foundGroups.count
            for cellIndex in indices { membership[cellIndex] = groupIndex }
            foundGroups.append(indices)
        }
        groups = foundGroups
        cellGroupIndices = membership
        fingerprint = Self.makeFingerprint(level: level, start: start, goal: goal)
    }

    func initialState() -> PuzzleSolverState {
        state(from: GameState(level: baseLevel, start: initialPlayer, goal: goal))
    }

    func state(from game: GameState) -> PuzzleSolverState {
        let snapshot = game.simulationSnapshot()
        let grabbedIndex = snapshot.grabbedTarget.flatMap { snapshot.level.index(x: $0.x, y: $0.y) }
        return PuzzleSolverState(
            column: snapshot.player.column,
            depth: snapshot.player.depth,
            elevation: snapshot.player.elevation,
            facing: snapshot.player.facing,
            grabbedCellIndex: grabbedIndex,
            grabFace: game.targetContact?.face,
            groupDepths: groups.map { group in
                group.first.map { snapshot.level.cells[$0].pullDepth } ?? 0
            },
            reachedRaisedFlagByWalking: snapshot.reachedFlagByWalking,
            isComplete: game.isComplete
        )
    }

    func snapshot(for state: PuzzleSolverState) -> GameSimulationSnapshot {
        var level = baseLevel
        for (groupIndex, cells) in groups.enumerated() where groupIndex < state.groupDepths.count {
            for cellIndex in cells { level.cells[cellIndex].pullDepth = state.groupDepths[groupIndex] }
        }
        let player = PlayerState(
            column: state.column,
            depth: state.depth,
            elevation: state.elevation,
            facing: state.facing
        )
        let grabbed = state.grabbedCellIndex.map {
            GridCellPosition(x: $0 % level.width, y: $0 / level.width)
        }
        return GameSimulationSnapshot(
            level: level,
            player: player,
            grabbedTarget: grabbed,
            reachedFlagByWalking: state.reachedRaisedFlagByWalking
        )
    }

    private static func makeFingerprint(level: Level, start: PlayerState, goal: LevelGoal) -> String {
        var bytes: [UInt8] = []
        func append(_ value: Int) {
            var little = Int64(value).littleEndian
            withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
        }
        append(level.width); append(level.height)
        append(level.palette.count)
        for color in level.palette {
            bytes.append(color.red)
            bytes.append(color.green)
            bytes.append(color.blue)
        }
        for cell in level.cells {
            bytes.append(cell.isOccupied ? 1 : 0)
            bytes.append(cell.colorIndex); bytes.append(cell.pullDepth); bytes.append(cell.groupID)
        }
        for manhole in level.manholes.sorted(by: { ($0.column, $0.row, $0.colorIndex) < ($1.column, $1.row, $1.colorIndex) }) {
            append(manhole.column); append(manhole.row); bytes.append(manhole.colorIndex)
        }
        for item in level.pulloutSwitches.sorted(by: { ($0.column, $0.row, $0.colorIndex) < ($1.column, $1.row, $1.colorIndex) }) {
            append(item.column); append(item.row); bytes.append(item.colorIndex)
        }
        for item in level.resetSwitches.sorted(by: { ($0.column, $0.depth) < ($1.column, $1.depth) }) {
            append(item.column); append(item.depth)
        }
        append(start.column); append(start.depth); append(start.elevation); bytes.append(start.facing.solverCode)
        append(goal.column); append(goal.depth); append(goal.elevation)
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in bytes { hash ^= UInt64(byte); hash &*= 1_099_511_628_211 }
        return String(format: "ai02-v1-%016llx", hash)
    }
}

nonisolated private extension GridDirection {
    var solverCode: UInt8 {
        switch self { case .up: 0; case .down: 1; case .left: 2; case .right: 3 }
    }
}

nonisolated enum PuzzleStructuralIssue: String, Equatable, Sendable {
    case unsupportedDimensions
    case incorrectCellCount
    case emptyPuzzle
    case invalidPalette
    case invalidInitialDepth
    case inconsistentGroupDepth
    case invalidPlayerStart
    case invalidGoal
    case invalidGadget
}

nonisolated struct PuzzleSolverStructuralValidator {
    func validate(level: Level, start: PlayerState, goal: LevelGoal) -> [PuzzleStructuralIssue] {
        var issues: [PuzzleStructuralIssue] = []
        if !(3...16).contains(level.width) || !(2...16).contains(level.height) {
            issues.append(.unsupportedDimensions)
        }
        if level.cells.count != level.width * level.height { issues.append(.incorrectCellCount); return issues }
        if !level.cells.contains(where: \.isOccupied) { issues.append(.emptyPuzzle) }
        if level.palette.isEmpty || Set(level.palette).count != level.palette.count
            || level.cells.contains(where: { $0.isOccupied && Int($0.colorIndex) >= level.palette.count }) {
            issues.append(.invalidPalette)
        }
        if level.cells.contains(where: { $0.isOccupied && $0.pullDepth > GameState.maxPullDepth }) { issues.append(.invalidInitialDepth) }
        var visited = Set<Int>()
        for index in level.cells.indices where level.cells[index].isOccupied && !visited.contains(index) {
            let group = level.connectedGroup(atX: index % level.width, y: index / level.width).compactMap { level.index(x: $0.x, y: $0.y) }
            visited.formUnion(group)
            if Set(group.map { level.cells[$0].pullDepth }).count > 1 { issues.append(.inconsistentGroupDepth) }
        }
        if !(0..<level.width).contains(start.column) || !(0...GameState.maxPlayerDepth).contains(start.depth)
            || !(0...level.height).contains(start.elevation) { issues.append(.invalidPlayerStart) }
        if !(0..<level.width).contains(goal.column) || goal.elevation < 0 || goal.elevation > level.height
            || goal.depth < 0 || goal.depth > GameState.maxPlayerDepth { issues.append(.invalidGoal) }
        if !issues.contains(.invalidPlayerStart),
           !GameState(level: level, start: start, goal: goal).isValidSimulationStart() {
            issues.append(.invalidPlayerStart)
        }
        if goal.elevation > 0 && goal.flagBlockCell(in: level) == nil {
            issues.append(.invalidGoal)
        }
        let gadgetCellsValid = level.manholes.allSatisfy { gadgetCellValid($0.column, $0.row, $0.colorIndex, level) }
            && level.pulloutSwitches.allSatisfy { gadgetCellValid($0.column, $0.row, $0.colorIndex, level) }
            && level.resetSwitches.allSatisfy { (0..<level.width).contains($0.column) && (1...GameState.maxPlayerDepth).contains($0.depth) }
        let uniqueIDs = Set(level.manholes.map(\.id)).count == level.manholes.count
            && Set(level.pulloutSwitches.map(\.id)).count == level.pulloutSwitches.count
            && Set(level.resetSwitches.map(\.id)).count == level.resetSwitches.count
        if !gadgetCellsValid || !uniqueIDs { issues.append(.invalidGadget) }
        return Array(Set(issues)).sorted { $0.rawValue < $1.rawValue }
    }

    private func gadgetCellValid(_ column: Int, _ row: Int, _ color: UInt8, _ level: Level) -> Bool {
        (0..<level.width).contains(column) && (0..<level.height).contains(row)
            && Int(color) < level.palette.count && level.cell(x: column, y: row)?.isOccupied == true
    }
}

nonisolated enum PuzzleSearchPreset: String, CaseIterable, Identifiable, Sendable {
    case quick
    case thorough
    case extended
    case unlimited
    var id: String { rawValue }
    var title: String {
        switch self {
        case .quick: "Quick"
        case .thorough: "Thorough"
        case .extended: "Extended"
        case .unlimited: "Unlimited Time"
        }
    }
    var configuration: PuzzleSearchConfiguration {
        switch self {
        case .quick:
            PuzzleSearchConfiguration(
                preset: self, maximumExpandedStates: 10_000, maximumDuration: 2,
                maximumVisitedStates: 50_000, maximumFrontierStates: 25_000
            )
        case .thorough:
            PuzzleSearchConfiguration(
                preset: self, maximumExpandedStates: 100_000, maximumDuration: 15,
                maximumVisitedStates: 250_000, maximumFrontierStates: 100_000
            )
        case .extended:
            PuzzleSearchConfiguration(
                preset: self, maximumExpandedStates: 300_000, maximumDuration: 60,
                maximumVisitedStates: 500_000, maximumFrontierStates: 200_000
            )
        case .unlimited:
            PuzzleSearchConfiguration(
                preset: self, maximumExpandedStates: 750_000, maximumDuration: .infinity,
                maximumVisitedStates: 1_000_000, maximumFrontierStates: 300_000,
                maximumSolutionLength: 500
            )
        }
    }
}

nonisolated struct PuzzleSearchConfiguration: Equatable, Sendable {
    let preset: PuzzleSearchPreset
    var maximumExpandedStates: Int
    var maximumDuration: TimeInterval
    var maximumVisitedStates = 250_000
    var maximumFrontierStates = 100_000
    var maximumSolutionLength = 300
    var heuristicWeight = 1.15
}

nonisolated enum PuzzleSolutionProvenance: String, Equatable, Sendable {
    case weightedAStar
    case knownConstructedSolution
    case verifiedCache
    case staircaseRoutePlanner

    var title: String {
        switch self {
        case .weightedAStar: "Weighted A* search"
        case .knownConstructedSolution: "Known constructed route"
        case .verifiedCache: "Verified cached route"
        case .staircaseRoutePlanner: "Staircase route planner"
        }
    }
}

nonisolated enum PuzzleSearchTermination: String, Equatable, Sendable {
    case solved, exhausted, nodeLimit, timeLimit, visitedLimit, frontierLimit, solutionLengthLimit, cancelled, invalid, verificationFailure
}

nonisolated struct PuzzleSolverDiagnostics: Equatable, Sendable {
    var highestElevationReached: Int
    var bestGoalDistance: Int
    var ineffectiveActionsRejected: Int
    var repeatedStatesRejected: Int
}

nonisolated struct PuzzleSolutionStep: Equatable, Sendable, Identifiable {
    let index: Int
    let action: SolverAction
    let expectedState: PuzzleSolverState
    var id: Int { index }
}

nonisolated struct VerifiedPuzzleSolution: Equatable, Sendable {
    let steps: [PuzzleSolutionStep]
    let gameplayMoveCount: Int
}

nonisolated enum PuzzleSolvabilityStatus: Equatable, Sendable {
    case notChecked
    case analyzing
    case invalidPuzzle([PuzzleStructuralIssue])
    case verifiedSolvable(VerifiedPuzzleSolution)
    case noSolutionFoundInSupportedModel
    case inconclusive
    case cancelled
    case internalVerificationFailure
}

nonisolated struct PuzzleSolvabilityResult: Equatable, Sendable {
    let status: PuzzleSolvabilityStatus
    let expandedStates: Int
    let visitedStates: Int
    let elapsedTime: TimeInterval
    let configuration: PuzzleSearchConfiguration
    let movementModel: SolverMovementModel
    let termination: PuzzleSearchTermination
    let diagnostics: PuzzleSolverDiagnostics
    let provenance: PuzzleSolutionProvenance
}

nonisolated struct PuzzleSolverProgress: Equatable, Sendable {
    let expandedStates: Int
    let visitedStates: Int
    let bestGoalDistance: Int
}

nonisolated struct PuzzleGameplaySimulationAdapter {
    let definition: PuzzleImmutableDefinition
    private let game: GameState

    init(definition: PuzzleImmutableDefinition) {
        self.definition = definition
        game = GameState(level: definition.baseLevel, start: definition.initialPlayer, goal: definition.goal)
    }

    func transition(from state: PuzzleSolverState, action: SolverAction) -> PuzzleSolverState? {
        game.restoreSimulationSnapshot(definition.snapshot(for: state))
        game.handle(action.playerAction)
        let result = definition.state(from: game)
        return result == state ? nil : result
    }

    func verify(_ steps: [PuzzleSolutionStep]) -> VerifiedPuzzleSolution? {
        let verificationGame = GameState(level: definition.baseLevel, start: definition.initialPlayer, goal: definition.goal)
        var previous = definition.state(from: verificationGame)
        for step in steps {
            verificationGame.handle(step.action.playerAction)
            let current = definition.state(from: verificationGame)
            guard current != previous, current == step.expectedState else { return nil }
            previous = current
        }
        guard verificationGame.isComplete else { return nil }
        return VerifiedPuzzleSolution(steps: steps, gameplayMoveCount: verificationGame.moveCount)
    }

    func replay(_ actions: [SolverAction]) -> VerifiedPuzzleSolution? {
        let verificationGame = GameState(
            level: definition.baseLevel,
            start: definition.initialPlayer,
            goal: definition.goal
        )
        var previous = definition.state(from: verificationGame)
        var steps: [PuzzleSolutionStep] = []
        for (offset, action) in actions.enumerated() {
            verificationGame.handle(action.playerAction)
            let current = definition.state(from: verificationGame)
            guard current != previous else { return nil }
            steps.append(PuzzleSolutionStep(index: offset + 1, action: action, expectedState: current))
            previous = current
        }
        guard verificationGame.isComplete else { return nil }
        return VerifiedPuzzleSolution(steps: steps, gameplayMoveCount: verificationGame.moveCount)
    }
}

nonisolated struct PuzzleSolvabilitySolver {
    private static let actions: [SolverAction] = [
        .move(.up), .move(.down), .move(.left), .move(.right),
        .jump, .grab, .release, .push, .pull
    ]

    func solve(
        level: Level,
        start: PlayerState,
        goal: LevelGoal,
        configuration: PuzzleSearchConfiguration,
        progress: (@Sendable (PuzzleSolverProgress) -> Void)? = nil
    ) -> PuzzleSolvabilityResult {
        let started = ProcessInfo.processInfo.systemUptime
        let issues = PuzzleSolverStructuralValidator().validate(level: level, start: start, goal: goal)
        guard issues.isEmpty else {
            return result(status: .invalidPuzzle(issues), termination: .invalid, expanded: 0, visited: 0, started: started, configuration: configuration, diagnostics: .init(highestElevationReached: start.elevation, bestGoalDistance: .max, ineffectiveActionsRejected: 0, repeatedStatesRejected: 0))
        }
        let definition = PuzzleImmutableDefinition(level: level, start: start, goal: goal)
        let adapter = PuzzleGameplaySimulationAdapter(definition: definition)
        let initial = definition.initialState()
        if initial.isComplete {
            let solution = VerifiedPuzzleSolution(steps: [], gameplayMoveCount: 0)
            return result(status: .verifiedSolvable(solution), termination: .solved, expanded: 0, visited: 1, started: started, configuration: configuration, diagnostics: .init(highestElevationReached: initial.elevation, bestGoalDistance: 0, ineffectiveActionsRejected: 0, repeatedStatesRejected: 0))
        }

        var nodes = [SolverSearchNodeRecord(state: initial, parent: nil, action: nil, depth: 0)]
        var frontier = SolverMinHeap<(Int, Double, Int)> { lhs, rhs in lhs.1 == rhs.1 ? lhs.2 < rhs.2 : lhs.1 < rhs.1 }
        frontier.insert((0, 0, 0))
        var bestDepth: [PuzzleSolverState: Int] = [initial: 0]
        var expanded = 0
        var sequence = 1
        var reachedSolutionLengthLimit = false
        var diagnostics = PuzzleSolverDiagnostics(highestElevationReached: initial.elevation, bestGoalDistance: distance(initial, definition: definition), ineffectiveActionsRejected: 0, repeatedStatesRejected: 0)

        while let entry = frontier.removeMinimum() {
            if Task.isCancelled {
                return result(status: .cancelled, termination: .cancelled, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
            }
            if expanded >= configuration.maximumExpandedStates {
                return result(status: .inconclusive, termination: .nodeLimit, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
            }
            if ProcessInfo.processInfo.systemUptime - started >= configuration.maximumDuration {
                return result(status: .inconclusive, termination: .timeLimit, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
            }
            let nodeIndex = entry.0
            let node = nodes[nodeIndex]
            guard bestDepth[node.state] == node.depth else { continue }
            expanded += 1
            if expanded.isMultiple(of: 250) {
                progress?(PuzzleSolverProgress(expandedStates: expanded, visitedStates: bestDepth.count, bestGoalDistance: diagnostics.bestGoalDistance))
            }
            for action in orderedActions(for: node.state, definition: definition) {
                guard let next = adapter.transition(from: node.state, action: action) else {
                    diagnostics.ineffectiveActionsRejected += 1
                    continue
                }
                let nextDepth = node.depth + 1
                guard nextDepth <= configuration.maximumSolutionLength else {
                    reachedSolutionLengthLimit = true
                    continue
                }
                if let known = bestDepth[next], known <= nextDepth {
                    diagnostics.repeatedStatesRejected += 1
                    continue
                }
                guard bestDepth.count < configuration.maximumVisitedStates else {
                    return result(status: .inconclusive, termination: .visitedLimit, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
                }
                guard frontier.count < configuration.maximumFrontierStates else {
                    return result(status: .inconclusive, termination: .frontierLimit, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
                }
                let heuristic = distance(next, definition: definition)
                diagnostics.highestElevationReached = max(diagnostics.highestElevationReached, next.elevation)
                diagnostics.bestGoalDistance = min(diagnostics.bestGoalDistance, heuristic)
                let priority = Double(nextDepth) + configuration.heuristicWeight * Double(heuristic)
                let nextIndex = nodes.count
                nodes.append(SolverSearchNodeRecord(state: next, parent: nodeIndex, action: action, depth: nextDepth))
                bestDepth[next] = nextDepth
                frontier.insert((nextIndex, priority, sequence))
                sequence += 1
                if next.isComplete {
                    let candidate = reconstruct(nodeIndex: nextIndex, nodes: nodes)
                    if let verified = adapter.verify(candidate) {
                        return result(status: .verifiedSolvable(verified), termination: .solved, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
                    }
                    return result(status: .internalVerificationFailure, termination: .verificationFailure, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
                }
            }
        }
        if reachedSolutionLengthLimit {
            return result(status: .inconclusive, termination: .solutionLengthLimit, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
        }
        return result(status: .noSolutionFoundInSupportedModel, termination: .exhausted, expanded: expanded, visited: bestDepth.count, started: started, configuration: configuration, diagnostics: diagnostics)
    }

    private func reconstruct(nodeIndex: Int, nodes: [SolverSearchNodeRecord]) -> [PuzzleSolutionStep] {
        var cursor: Int? = nodeIndex
        var reversed: [(SolverAction, PuzzleSolverState)] = []
        while let index = cursor {
            let node = nodes[index]
            if let action = node.action { reversed.append((action, node.state)) }
            cursor = node.parent
        }
        return reversed.reversed().enumerated().map { PuzzleSolutionStep(index: $0.offset + 1, action: $0.element.0, expectedState: $0.element.1) }
    }

    private func orderedActions(
        for state: PuzzleSolverState,
        definition: PuzzleImmutableDefinition
    ) -> [SolverAction] {
        let goal = definition.goal
        let targetDepth = currentGoalDepth(in: state, definition: definition)
        var preferred: [SolverAction] = []
        if state.column < goal.column { preferred.append(.move(.right)) }
        if state.column > goal.column { preferred.append(.move(.left)) }
        if state.depth < targetDepth { preferred.append(.move(.down)) }
        if state.depth > targetDepth { preferred.append(.move(.up)) }
        if state.elevation != goal.elevation { preferred.append(.jump) }
        if state.grabbedCellIndex != nil {
            preferred.append(contentsOf: [.pull, .push, .release])
        } else {
            preferred.append(.grab)
        }
        preferred.append(contentsOf: Self.actions)
        var seen = Set<SolverAction>()
        return preferred.filter { seen.insert($0).inserted }
    }

    private func distance(_ state: PuzzleSolverState, definition: PuzzleImmutableDefinition) -> Int {
        let goal = definition.goal
        return abs(state.column - goal.column)
            + abs(state.depth - currentGoalDepth(in: state, definition: definition))
            + abs(state.elevation - goal.elevation) * 2
    }

    private func currentGoalDepth(
        in state: PuzzleSolverState,
        definition: PuzzleImmutableDefinition
    ) -> Int {
        guard let cell = definition.goal.flagBlockCell(in: definition.baseLevel),
              let cellIndex = definition.baseLevel.index(x: cell.x, y: cell.y),
              let groupIndex = definition.cellGroupIndices[cellIndex],
              state.groupDepths.indices.contains(groupIndex) else {
            return definition.goal.depth
        }
        return Int(state.groupDepths[groupIndex])
    }

    private func result(status: PuzzleSolvabilityStatus, termination: PuzzleSearchTermination, expanded: Int, visited: Int, started: TimeInterval, configuration: PuzzleSearchConfiguration, diagnostics: PuzzleSolverDiagnostics) -> PuzzleSolvabilityResult {
        PuzzleSolvabilityResult(status: status, expandedStates: expanded, visitedStates: visited, elapsedTime: ProcessInfo.processInfo.systemUptime - started, configuration: configuration, movementModel: .classicCardinalV1, termination: termination, diagnostics: diagnostics, provenance: .weightedAStar)
    }
}

/// Shared layered analysis entry point for the editor, hints, and future editing tools.
/// Every reused or specialized route is replayed against authoritative gameplay before publication.
nonisolated struct PuzzleSolvabilityAnalyzer {
    func analyze(
        level: Level,
        start: PlayerState,
        goal: LevelGoal,
        configuration: PuzzleSearchConfiguration,
        knownSolution: VerifiedPuzzleSolution? = nil,
        cachedSolution: VerifiedPuzzleSolution? = nil,
        persistedActions: [SolverAction]? = nil,
        progress: (@Sendable (PuzzleSolverProgress) -> Void)? = nil
    ) -> PuzzleSolvabilityResult {
        let started = ProcessInfo.processInfo.systemUptime
        let issues = PuzzleSolverStructuralValidator().validate(level: level, start: start, goal: goal)
        guard issues.isEmpty else {
            return reusedResult(
                status: .invalidPuzzle(issues), termination: .invalid,
                solution: nil, provenance: .weightedAStar,
                started: started, configuration: configuration, start: start
            )
        }

        let definition = PuzzleImmutableDefinition(level: level, start: start, goal: goal)
        let adapter = PuzzleGameplaySimulationAdapter(definition: definition)
        if let knownSolution, let verified = adapter.verify(knownSolution.steps) {
            return reusedResult(
                status: .verifiedSolvable(verified), termination: .solved,
                solution: verified, provenance: .knownConstructedSolution,
                started: started, configuration: configuration, start: start
            )
        }
        if let cachedSolution, let verified = adapter.verify(cachedSolution.steps) {
            return reusedResult(
                status: .verifiedSolvable(verified), termination: .solved,
                solution: verified, provenance: .verifiedCache,
                started: started, configuration: configuration, start: start
            )
        }
        if let persistedActions, let verified = adapter.replay(persistedActions) {
            return reusedResult(
                status: .verifiedSolvable(verified), termination: .solved,
                solution: verified, provenance: .verifiedCache,
                started: started, configuration: configuration, start: start
            )
        }
        if let route = StaircaseRoutePlanner.route(
            level: level, player: start, grabbedTarget: nil, goal: goal
        ), let verified = adapter.verify(route.solution.steps) {
            return reusedResult(
                status: .verifiedSolvable(verified), termination: .solved,
                solution: verified, provenance: .staircaseRoutePlanner,
                started: started, configuration: configuration, start: start
            )
        }
        return PuzzleSolvabilitySolver().solve(
            level: level, start: start, goal: goal,
            configuration: configuration, progress: progress
        )
    }

    private func reusedResult(
        status: PuzzleSolvabilityStatus,
        termination: PuzzleSearchTermination,
        solution: VerifiedPuzzleSolution?,
        provenance: PuzzleSolutionProvenance,
        started: TimeInterval,
        configuration: PuzzleSearchConfiguration,
        start: PlayerState
    ) -> PuzzleSolvabilityResult {
        PuzzleSolvabilityResult(
            status: status,
            expandedStates: 0,
            visitedStates: solution == nil ? 0 : 1,
            elapsedTime: ProcessInfo.processInfo.systemUptime - started,
            configuration: configuration,
            movementModel: .classicCardinalV1,
            termination: termination,
            diagnostics: PuzzleSolverDiagnostics(
                highestElevationReached: start.elevation,
                bestGoalDistance: solution == nil ? .max : 0,
                ineffectiveActionsRejected: 0,
                repeatedStatesRejected: 0
            ),
            provenance: provenance
        )
    }
}

nonisolated private struct SolverSearchNodeRecord {
    let state: PuzzleSolverState
    let parent: Int?
    let action: SolverAction?
    let depth: Int
}

nonisolated private struct SolverMinHeap<Element> {
    private var elements: [Element] = []
    private let orderedBefore: (Element, Element) -> Bool
    init(orderedBefore: @escaping (Element, Element) -> Bool) { self.orderedBefore = orderedBefore }
    var count: Int { elements.count }
    mutating func insert(_ element: Element) {
        elements.append(element)
        var child = elements.count - 1
        while child > 0 {
            let parent = (child - 1) / 2
            guard orderedBefore(elements[child], elements[parent]) else { break }
            elements.swapAt(child, parent); child = parent
        }
    }
    mutating func removeMinimum() -> Element? {
        guard !elements.isEmpty else { return nil }
        if elements.count == 1 { return elements.removeLast() }
        let result = elements[0]
        elements[0] = elements.removeLast()
        var parent = 0
        while true {
            let left = parent * 2 + 1, right = left + 1
            var candidate = parent
            if left < elements.count && orderedBefore(elements[left], elements[candidate]) { candidate = left }
            if right < elements.count && orderedBefore(elements[right], elements[candidate]) { candidate = right }
            guard candidate != parent else { break }
            elements.swapAt(parent, candidate); parent = candidate
        }
        return result
    }
}
