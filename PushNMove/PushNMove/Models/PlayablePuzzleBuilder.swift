import Foundation

nonisolated struct ArtworkFidelityMetrics: Equatable, Sendable {
    let originalOccupiedCells: Int
    let addedOccupiedCells: Int
    let removedOccupiedCells: Int
    let recoloredCells: Int
    let silhouetteOverlap: Double
    let perceptualColorDifference: Double
    let preservedNegativeSpaces: Int
    let originalNegativeSpaces: Int

    var geometryChanges: Int { addedOccupiedCells + removedOccupiedCells }
}

nonisolated enum ConstructionEffort: String, CaseIterable, Hashable, Sendable {
    case quick, balanced, thorough, extended, unlimited

    var candidateLimit: Int {
        switch self { case .quick: 4; case .balanced: 24; case .thorough: 64; case .extended: 128; case .unlimited: 256 }
    }

    var duration: TimeInterval {
        switch self { case .quick: 1; case .balanced: 5; case .thorough: 15; case .extended: 60; case .unlimited: .greatestFiniteMagnitude }
    }

    var title: String { rawValue.capitalized }
}

nonisolated enum ArtworkPreservationPreference: String, CaseIterable, Hashable, Sendable {
    case preserveArtwork, balanced, prioritizeGameplay, artworkOnly
}

nonisolated struct ConstructionCandidateDiagnostic: Equatable, Sendable {
    let strategy: String
    let paletteSize: Int?
    let goal: GridCellPosition?
    let gizmosConsidered: Int
    let gizmosPlaced: Int
    let status: String
    let rejectionReason: String?
    let solverStatesExpanded: Int
    let solverDuration: TimeInterval
    let termination: PuzzleSearchTermination?
    let fidelity: ArtworkFidelityMetrics?
}

nonisolated struct ConstructionDiagnostics: Equatable, Sendable {
    let candidates: [ConstructionCandidateDiagnostic]
    /// Number of deterministic plans created before the shared budget was
    /// applied. It may exceed `candidates.count` when the budget ends early.
    let candidatePlansConsidered: Int
    let selectedStrategy: String?
    let fallbackReason: String?
    let elapsedTime: TimeInterval
    let wasCancelled: Bool

    init(candidates: [ConstructionCandidateDiagnostic], candidatePlansConsidered: Int = 0, selectedStrategy: String?, fallbackReason: String?, elapsedTime: TimeInterval, wasCancelled: Bool) {
        self.candidates = candidates
        self.candidatePlansConsidered = candidatePlansConsidered
        self.selectedStrategy = selectedStrategy
        self.fallbackReason = fallbackReason
        self.elapsedTime = elapsedTime
        self.wasCancelled = wasCancelled
    }

    var proposedCandidates: Int { candidates.count }
    var solverSubmittedCandidates: Int { candidates.filter { $0.status != "invalid" }.count }
    var verifiedCandidates: Int { candidates.filter { $0.status == "verified" }.count }
    var timedOutCandidates: Int { candidates.filter { $0.termination == .timeLimit }.count }
    var replayRejectedCandidates: Int { candidates.filter { $0.rejectionReason == "independent replay failed" }.count }
}

/// A fast construction-time view of the artwork. It deliberately does not
/// claim that a route is playable: only the authoritative solver and replay
/// can make that claim. The analysis is used to order goals and gadget
/// candidates around likely progression bottlenecks.
nonisolated struct RouteReachabilityAnalysis: Equatable, Sendable {
    let isApproximate: Bool
    let exposedSurfaces: [GridCellPosition]
    let groundedCells: [GridCellPosition]
    let connectedMovableGroups: Int
    let highestExposedRow: Int?
    let legalGoalCandidates: [GridCellPosition]
    let progressionBottlenecks: [GridCellPosition]
}

/// Turns pixel art into a puzzle that is guaranteed to be solvable.
///
/// In this game a "piece" is every block of one color that touches another
/// of the same color, and the climber can only rise one block at a time.
/// Pixel art on its own is almost never climbable, so the builder works the
/// other way round:
///
/// 1. It lays a staircase into the picture: one piece per column, each
///    rooted on the floor so it can be pulled out from the ground, with tops
///    that rise one row per column up to the goal. Stair pieces follow the
///    picture's own colors wherever possible; only where a column has no
///    matching color does it recolor a few cells, and it picks the staircase
///    position that changes the picture least.
/// 2. Neighbouring pieces of the same color get slightly different shades
///    so they stay separate pieces.
/// 3. It writes down the solution (pull each stair piece, then climb) and
///    replays it through the real game rules. Only a replay that reaches the
///    goal counts as verified.
nonisolated struct PlayablePuzzleBuilder: Sendable {
    struct Options: Sendable {
        /// Picks a different staircase layout (0 = the most faithful one).
        var variation: Int = 0
        /// Largest piece for the decorative (non-staircase) areas.
        var decorativePieceSize = 8
        var explicitGoal: (column: Int, row: Int)? = nil
        /// Defaults are intentionally interactive; callers can raise these for
        /// detached/offline generation without changing gameplay rules.
        /// A positive value is an explicit legacy override. `-1` means use the
        /// selected effort budget; `0` intentionally disables candidate search.
        var candidateLimit = -1
        var maximumSearchDuration: TimeInterval = 0.10
        var maximumExpandedStates = 1_000
        var paletteSizes = [4, 6, 8, 10, 12]
        var enableManholes = true
        var seed: UInt64 = 1
        var effort: ConstructionEffort = .quick
        var preservation: ArtworkPreservationPreference = .balanced
    }

    enum Verification: Equatable, Sendable {
        case verified(solutionSteps: Int)
        case unverified(String)

        var isVerified: Bool {
            if case .verified = self { return true }
            return false
        }

        var summary: String {
            switch self {
            case .verified(let steps): "Verified solvable: a \(steps)-step solution was replayed with the game rules."
            case .unverified(let reason): "Not verified: \(reason)"
            }
        }
    }

    struct Result: Sendable {
        let draft: LevelEditorDraft
        let verification: Verification
        let pieceCount: Int
        /// Picture cells whose color was changed to make the staircase.
        let recoloredCells: Int
        let solution: [PlayerAction]
        let layoutCount: Int
        let fidelity: ArtworkFidelityMetrics?
        let strategy: String
        let evaluatedCandidates: Int
        let diagnostics: ConstructionDiagnostics

        init(
            draft: LevelEditorDraft,
            verification: Verification,
            pieceCount: Int,
            recoloredCells: Int,
            solution: [PlayerAction],
            layoutCount: Int,
            fidelity: ArtworkFidelityMetrics? = nil,
            strategy: String = "staircase fallback",
            evaluatedCandidates: Int = 0,
            diagnostics: ConstructionDiagnostics = ConstructionDiagnostics(candidates: [], selectedStrategy: nil, fallbackReason: nil, elapsedTime: 0, wasCancelled: false)
        ) {
            self.draft = draft
            self.verification = verification
            self.pieceCount = pieceCount
            self.recoloredCells = recoloredCells
            self.solution = solution
            self.layoutCount = layoutCount
            self.fidelity = fidelity
            self.strategy = strategy
            self.evaluatedCandidates = evaluatedCandidates
            self.diagnostics = diagnostics
        }
    }

    private struct ConstructionAttempt {
        let result: Result?
        let diagnostics: ConstructionDiagnostics
    }

    /// Shade offsets (OKLab lightness) used to separate neighbouring pieces
    /// of the same color. Small enough that the picture still reads as one color.
    /// Pieces are told apart by exact color, so a tiny change is enough to
    /// keep neighbours separate while the picture looks the same.
    static let shadeOffsets: [Double] = [0, 0.03, -0.03, 0.06, -0.06, 0.09, -0.09, 0.12, -0.12, 0.15, -0.15]

    /// Builds the least destructive verified candidate before using the legacy
    /// staircase route. All candidates are checked through the authoritative
    /// solver and are bounded by the supplied options.
    func buildArtworkPreserving(_ rawArt: ArtworkGrid, options: Options = Options()) -> Result? {
        artworkPreservingAttempt(rawArt, options: options).result
    }

    private func artworkPreservingAttempt(_ rawArt: ArtworkGrid, options: Options = Options()) -> ConstructionAttempt {
        let started = ProcessInfo.processInfo.systemUptime
        let source = Self.fitted(rawArt.trimmed())
        let goalPositions = Self.goalCandidates(for: source, explicit: options.explicitGoal)
        guard !goalPositions.isEmpty else {
            let diagnostic = ConstructionCandidateDiagnostic(strategy: "goal selection", paletteSize: nil, goal: nil, gizmosConsidered: 0, gizmosPlaced: 0, status: "invalid", rejectionReason: "no legal artwork goal candidates", solverStatesExpanded: 0, solverDuration: 0, termination: .invalid, fidelity: nil)
            return ConstructionAttempt(result: nil, diagnostics: ConstructionDiagnostics(candidates: [diagnostic], selectedStrategy: nil, fallbackReason: "no legal artwork goal candidates", elapsedTime: ProcessInfo.processInfo.systemUptime - started, wasCancelled: Task.isCancelled))
        }
        var candidates: [Result] = []
        var diagnostics: [ConstructionCandidateDiagnostic] = []
        var evaluated = 0
        let limit = Self.effectiveCandidateLimit(options)
        let deadline = started + min(options.maximumSearchDuration == 0.10 ? options.effort.duration : options.maximumSearchDuration, options.effort.duration)
        let pieces = Self.partition(source, maxPieceSize: options.decorativePieceSize, horizontalBias: true, seed: options.seed)
        let palettes: [Int?] = [nil] + options.paletteSizes.map { min(max($0, 1), 14) }
        let plans: [(String, Int?, (column: Int, row: Int), LevelEditorDraft?)] = {
            var result: [(String, Int?, (column: Int, row: Int), LevelEditorDraft?)] = []
            // Interleave goals and palettes so one early goal cannot consume the
            // whole budget before adaptive palettes and alternative elevations run.
            for round in 0..<max(goalPositions.count, palettes.count) {
                if round < goalPositions.count {
                    let goal = goalPositions[round]
                    for palette in palettes {
                        let (level, _) = Self.makeLevel(from: source, pieceIDs: pieces, paletteLimit: palette)
                        result.append(("original silhouette", palette, goal, LevelEditorDraft(level: level, goalColumn: goal.column, goalRow: goal.row)))
                    }
                }
            }
            if options.enableManholes, let base = Self.originalDraft(source: source, options: options) {
                let excluded = Set(goalPositions.map { GridCellPosition(x: $0.column, y: $0.row) })
                for pair in Self.manholePairs(in: base.level, excluding: excluded).prefix(12) {
                    var draft = base
                    _ = draft.placePuzzleObject(.manhole, x: pair.first.x, y: pair.first.y, colorIndex: pair.colorIndex, resetDepth: 1)
                    _ = draft.placePuzzleObject(.manhole, x: pair.second.x, y: pair.second.y, colorIndex: pair.colorIndex, resetDepth: 1)
                    let goal = goalPositions[0]
                    result.append(("original silhouette with manhole pair", nil, goal, draft))
                }
            }
            return result
        }()
        for plan in plans {
            if evaluated >= limit || Task.isCancelled || ProcessInfo.processInfo.systemUptime >= deadline { break }
            guard let draft = plan.3 else { continue }
            evaluated += 1
            let remaining = max(0.01, deadline - ProcessInfo.processInfo.systemUptime)
            let evaluation = Self.verifiedCandidate(draft: draft, source: source, strategy: plan.0, paletteSize: plan.1, goal: GridCellPosition(x: plan.2.column, y: plan.2.row), options: options, pieceCount: draft.level.visualRegions().count, evaluated: evaluated, maximumDuration: remaining)
            diagnostics.append(evaluation.diagnostic)
            if let result = evaluation.result { candidates.append(result) }
        }
        let selected = Self.rankCandidates(candidates).first
        let attemptDiagnostics = ConstructionDiagnostics(candidates: diagnostics, candidatePlansConsidered: plans.count, selectedStrategy: selected?.strategy, fallbackReason: selected == nil ? "no candidate was independently verified" : nil, elapsedTime: ProcessInfo.processInfo.systemUptime - started, wasCancelled: Task.isCancelled)
        if let selected {
            return ConstructionAttempt(result: Self.withDiagnostics(selected, diagnostics: attemptDiagnostics), diagnostics: attemptDiagnostics)
        }
        return ConstructionAttempt(result: nil, diagnostics: attemptDiagnostics)
    }

    struct Staircase {
        var art: ArtworkGrid
        var stairs: [[Int]]        // cell indices of each stair piece, bottom stair first
        var tops: [Int]            // the cell each stair's top is
        var cost: Double
        var recolored: Int
        var direction: Int
    }

    func build(_ rawArt: ArtworkGrid, options: Options = Options()) -> Result {
        if options.preservation == .artworkOnly {
            return Self.makeArtworkOnlyResult(rawArt, options: options)
        }
        let attempt = artworkPreservingAttempt(rawArt, options: options)
        if let preserved = attempt.result {
            return preserved
        }
        if options.preservation == .preserveArtwork {
            let source = Self.fitted(rawArt.trimmed())
            if let draft = Self.originalDraft(source: source, options: options) {
                return Self.withDiagnostics(Result(
                    draft: draft,
                    verification: .unverified("no faithful playable construction was verified within the selected search budget; staircase fallback was not used."),
                    pieceCount: draft.level.visualRegions().count,
                    recoloredCells: 0,
                    solution: [],
                    layoutCount: 0,
                    fidelity: Self.fidelity(original: source, candidate: draft.level),
                    strategy: "preserve artwork (unverified)",
                    diagnostics: attempt.diagnostics
                ), diagnostics: attempt.diagnostics, evaluatedCandidates: attempt.diagnostics.candidates.count)
            }
        }
        let fallback = buildStaircase(rawArt, options: options)
        let fallbackDiagnostics = ConstructionDiagnostics(candidates: attempt.diagnostics.candidates, candidatePlansConsidered: attempt.diagnostics.candidatePlansConsidered, selectedStrategy: "staircase fallback", fallbackReason: attempt.diagnostics.fallbackReason ?? "artwork-preserving construction was unavailable", elapsedTime: attempt.diagnostics.elapsedTime, wasCancelled: attempt.diagnostics.wasCancelled)
        return Self.withDiagnostics(fallback, diagnostics: fallbackDiagnostics, evaluatedCandidates: attempt.diagnostics.candidates.count)
    }

    private func buildStaircase(_ rawArt: ArtworkGrid, options: Options) -> Result {
        let base = Self.withBackdrop(Self.fitted(rawArt.trimmed()))
        let layouts = Self.staircaseLayouts(for: base).sorted { $0.cost < $1.cost }
        guard !layouts.isEmpty else {
            let (level, pieces) = Self.makeLevel(from: base, pieceIDs: Self.partition(base, maxPieceSize: options.decorativePieceSize, horizontalBias: true, seed: 1))
            return Result(
                draft: LevelEditorDraft(level: level, goalColumn: base.width / 2),
                verification: .unverified("this picture is too tall to climb at this size. Try a smaller height."),
                pieceCount: pieces, recoloredCells: 0, solution: [], layoutCount: 0,
                strategy: "staircase fallback",
                diagnostics: ConstructionDiagnostics(candidates: [], selectedStrategy: nil, fallbackReason: "no staircase layout fit the dimensions", elapsedTime: 0, wasCancelled: Task.isCancelled)
            )
        }
        // Try layouts starting from the requested variation; the first that
        // replays successfully wins.
        for offset in 0..<layouts.count {
            let layout = layouts[(options.variation + offset) % layouts.count]
            let pieceIDs = Self.pieceIDs(for: layout, decorativePieceSize: options.decorativePieceSize, seed: UInt64(options.variation + 1))
            let (level, pieces) = Self.makeLevel(from: layout.art, pieceIDs: pieceIDs)
            let goalColumn = layout.tops.last! % layout.art.width
            let draft = LevelEditorDraft(level: level, goalColumn: goalColumn)
            let solution = Self.solution(for: layout, level: level)
            if Self.replay(solution, draft: draft) {
                return Result(
                    draft: draft,
                    verification: .verified(solutionSteps: solution.count),
                    pieceCount: pieces,
                    recoloredCells: layout.recolored,
                    solution: solution,
                    layoutCount: layouts.count,
                    strategy: "staircase fallback",
                    diagnostics: ConstructionDiagnostics(candidates: [], selectedStrategy: "staircase fallback", fallbackReason: "faithful candidates were not verified", elapsedTime: 0, wasCancelled: Task.isCancelled)
                )
            }
        }
        let layout = layouts[options.variation % layouts.count]
        let (level, pieces) = Self.makeLevel(from: layout.art, pieceIDs: Self.pieceIDs(for: layout, decorativePieceSize: options.decorativePieceSize, seed: 1))
        return Result(
            draft: LevelEditorDraft(level: level, goalColumn: layout.tops.last! % layout.art.width),
            verification: .unverified("the planned solution did not replay. You can still edit and test it."),
            pieceCount: pieces, recoloredCells: layout.recolored, solution: [], layoutCount: layouts.count,
            strategy: "staircase fallback",
            diagnostics: ConstructionDiagnostics(candidates: [], selectedStrategy: nil, fallbackReason: "staircase replay failed", elapsedTime: 0, wasCancelled: Task.isCancelled)
        )
    }

    static func fidelity(original: ArtworkGrid, candidate: Level) -> ArtworkFidelityMetrics {
        let source = original.trimmed()
        let maxX = max(0, candidate.width - source.width)
        let maxY = max(0, candidate.height - source.height)
        var best: (score: Int, metrics: ArtworkFidelityMetrics)?
        for offsetY in 0...maxY {
            for offsetX in 0...maxX {
                var added = 0, removed = 0, recolored = 0, negative = 0, originalNegative = 0
                var colorDistance = 0.0
                var overlap = 0
                for y in 0..<source.height { for x in 0..<source.width {
                    let sourceColor = source[x, y]
                    let candidateCell = candidate.cell(x: x + offsetX, y: y + offsetY)
                    let candidateColor = candidateCell.flatMap { $0.isOccupied ? LevelColorPalette.color(at: $0.colorIndex, in: candidate.palette) : nil }
                    if sourceColor != nil { if candidateColor != nil { overlap += 1 } else { removed += 1 } }
                    else { originalNegative += 1; if candidateColor == nil { negative += 1 } else { added += 1 } }
                    if let sourceColor, let candidateColor {
                        let distance = sourceColor.perceptualDistance(to: candidateColor)
                        colorDistance += distance
                        if distance > 0.015 { recolored += 1 }
                    }
                }}
                let score = overlap * 10 + negative - added * 4 - removed * 4 - recolored
                let metrics = ArtworkFidelityMetrics(
                    originalOccupiedCells: source.occupiedCount,
                    addedOccupiedCells: added,
                    removedOccupiedCells: removed,
                    recoloredCells: recolored,
                    silhouetteOverlap: source.occupiedCount == 0 ? 1 : Double(overlap) / Double(source.occupiedCount),
                    perceptualColorDifference: source.occupiedCount == 0 ? 0 : colorDistance / Double(max(1, overlap)),
                    preservedNegativeSpaces: negative,
                    originalNegativeSpaces: originalNegative
                )
                if best == nil || score > best!.score { best = (score, metrics) }
            }
        }
        return best?.metrics ?? ArtworkFidelityMetrics(originalOccupiedCells: 0, addedOccupiedCells: 0, removedOccupiedCells: 0, recoloredCells: 0, silhouetteOverlap: 1, perceptualColorDifference: 0, preservedNegativeSpaces: 0, originalNegativeSpaces: 0)
    }

    /// Estimates where a climber can initially stand and where progression is
    /// likely to narrow. This is intentionally conservative and approximate;
    /// it never replaces `PuzzleSolvabilitySolver` or independent replay.
    static func analyzeRoute(in level: Level) -> RouteReachabilityAnalysis {
        var exposed: [GridCellPosition] = []
        var grounded: [GridCellPosition] = []
        var goals: [GridCellPosition] = []
        var bottlenecks: [GridCellPosition] = []
        let bottomRow = level.height - 1

        for y in 0..<level.height {
            for x in 0..<level.width {
                guard level.cell(x: x, y: y)?.isOccupied == true else { continue }
                let position = GridCellPosition(x: x, y: y)
                let aboveEmpty = y == 0 || level.cell(x: x, y: y - 1)?.isOccupied != true
                let belowOccupied = y < bottomRow && level.cell(x: x, y: y + 1)?.isOccupied == true
                if aboveEmpty { exposed.append(position) }
                if y == bottomRow || belowOccupied { grounded.append(position) }
                if aboveEmpty && (y == 0 || belowOccupied) { goals.append(position) }

                let leftBlocked = x == 0 || level.cell(x: x - 1, y: y)?.isOccupied == true
                let rightBlocked = x == level.width - 1 || level.cell(x: x + 1, y: y)?.isOccupied == true
                if aboveEmpty && leftBlocked && rightBlocked { bottlenecks.append(position) }
            }
        }

        var visited = Set<Int>()
        var groups = 0
        for index in level.cells.indices where level.cells[index].isOccupied && !visited.contains(index) {
            groups += 1
            for cell in level.connectedGroup(atX: index % level.width, y: index / level.width) {
                if let cellIndex = level.index(x: cell.x, y: cell.y) { visited.insert(cellIndex) }
            }
        }

        return RouteReachabilityAnalysis(
            isApproximate: true,
            exposedSurfaces: exposed,
            groundedCells: grounded,
            connectedMovableGroups: groups,
            highestExposedRow: exposed.map(\.y).min(),
            legalGoalCandidates: goals,
            progressionBottlenecks: bottlenecks
        )
    }

    private static func originalDraft(source: ArtworkGrid, options: Options) -> LevelEditorDraft? {
        let pieces = partition(source, maxPieceSize: options.decorativePieceSize, horizontalBias: true, seed: options.seed)
        let (level, _) = makeLevel(from: source, pieceIDs: pieces, paletteLimit: nil)
        let goal = goalCandidates(for: source, explicit: options.explicitGoal).first ?? (source.width / 2, 0)
        return LevelEditorDraft(level: level, goalColumn: goal.column, goalRow: goal.row)
    }

    /// Creates an editor draft directly from the converted artwork. This route
    /// intentionally does not partition, recolor, add a backdrop, add gizmos,
    /// or invoke staircase construction.
    private static func makeArtworkOnlyResult(_ rawArt: ArtworkGrid, options: Options) -> Result {
        let source = Self.fitted(rawArt)
        var level = Level(width: source.width, height: source.height)
        level.palette = source.distinctColors.isEmpty ? [LevelColor.legacy[0]] : source.distinctColors
        for y in 0..<source.height {
            for x in 0..<source.width {
                guard let color = source[x, y] else { continue }
                let colorIndex = level.palette.firstIndex(of: color) ?? 0
                level.setCell(x: x, y: y, cell: .block(colorIndex: UInt8(colorIndex)))
            }
        }
        let goal = goalCandidates(for: source, explicit: options.explicitGoal).first
            ?? (source.width / 2, max(0, source.height - 1))
        let draft = LevelEditorDraft(level: level, goalColumn: goal.column, goalRow: goal.row)
        let diagnostics = ConstructionDiagnostics(
            candidates: [],
            candidatePlansConsidered: 0,
            selectedStrategy: "artwork only",
            fallbackReason: "manual construction has not been verified",
            elapsedTime: 0,
            wasCancelled: Task.isCancelled
        )
        return Result(
            draft: draft,
            verification: .unverified("manual artwork construction has not been verified; edit the draft and run solvability analysis when ready."),
            pieceCount: level.visualRegions().count,
            recoloredCells: 0,
            solution: [],
            layoutCount: 0,
            fidelity: Self.fidelity(original: source, candidate: level),
            strategy: "artwork only",
            evaluatedCandidates: 0,
            diagnostics: diagnostics
        )
    }

    private static func effectiveCandidateLimit(_ options: Options) -> Int {
        if options.candidateLimit == 0 { return 0 }
        if options.candidateLimit > 0 { return min(options.candidateLimit, options.effort.candidateLimit) }
        return options.effort.candidateLimit
    }

    private static func goalCandidates(for source: ArtworkGrid, explicit: (column: Int, row: Int)?) -> [(column: Int, row: Int)] {
        if let explicit {
            guard (0..<source.width).contains(explicit.column),
                  (0..<source.height).contains(explicit.row),
                  source[explicit.column, explicit.row] != nil else { return [] }
            return [explicit]
        }
        return source.cells.indices.compactMap { index in
            guard source.cells[index] != nil else { return nil }
            return (index % source.width, index / source.width)
        }.sorted { lhs, rhs in lhs.1 == rhs.1 ? abs(lhs.0 - source.width / 2) < abs(rhs.0 - source.width / 2) : lhs.1 < rhs.1 }
        .prefix(6).map { $0 }
    }

    private static func manholePairs(in level: Level, excluding: Set<GridCellPosition>) -> [(first: GridCellPosition, second: GridCellPosition, colorIndex: UInt8)] {
        var result: [(GridCellPosition, GridCellPosition, UInt8)] = []
        for firstIndex in level.cells.indices where level.cells[firstIndex].isOccupied {
            let first = GridCellPosition(x: firstIndex % level.width, y: firstIndex / level.width)
            guard !excluding.contains(first) else { continue }
            for secondIndex in (firstIndex + 1)..<level.cells.count where level.cells[secondIndex].isOccupied {
                let second = GridCellPosition(x: secondIndex % level.width, y: secondIndex / level.width)
                guard !excluding.contains(second), first.y != second.y, level.cells[firstIndex].colorIndex == level.cells[secondIndex].colorIndex else { continue }
                result.append((first, second, level.cells[firstIndex].colorIndex))
                if result.count == 12 { return result }
            }
        }
        return result
    }

    private struct CandidateEvaluation {
        let result: Result?
        let diagnostic: ConstructionCandidateDiagnostic
    }

    private static func verifiedCandidate(draft: LevelEditorDraft, source: ArtworkGrid, strategy: String, paletteSize: Int?, goal: GridCellPosition, options: Options, pieceCount: Int, evaluated: Int, maximumDuration: TimeInterval) -> CandidateEvaluation {
        let placed = draft.level.manholes.count + draft.level.pulloutSwitches.count + draft.level.resetSwitches.count
        let considered = strategy.contains("manhole") ? 8 : 0
        guard draft.gadgetValidationIssues.isEmpty, let levelGoal = draft.makeGame().goal else {
            return CandidateEvaluation(result: nil, diagnostic: ConstructionCandidateDiagnostic(strategy: strategy, paletteSize: paletteSize, goal: goal, gizmosConsidered: considered, gizmosPlaced: placed, status: "invalid", rejectionReason: "gadget or goal validation failed", solverStatesExpanded: 0, solverDuration: 0, termination: .invalid, fidelity: nil))
        }
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumDuration = maximumDuration
        configuration.maximumExpandedStates = options.maximumExpandedStates
        // Candidate evaluation must honor the construction deadline. The general
        // analyzer has a legacy staircase shortcut whose route planner is not
        // deadline-aware; generated candidates use the same authoritative solver
        // directly so a search cannot escape the shared generation budget.
        let analysis = PuzzleSolvabilitySolver().solve(level: draft.level, start: draft.makeGame().player, goal: levelGoal, configuration: configuration)
        let fidelity = Self.fidelity(original: source, candidate: draft.level)
        guard case .verifiedSolvable(let verified) = analysis.status else {
            return CandidateEvaluation(result: nil, diagnostic: ConstructionCandidateDiagnostic(strategy: strategy, paletteSize: paletteSize, goal: goal, gizmosConsidered: considered, gizmosPlaced: placed, status: "not verified", rejectionReason: analysis.termination.rawValue, solverStatesExpanded: analysis.expandedStates, solverDuration: analysis.elapsedTime, termination: analysis.termination, fidelity: fidelity))
        }
        let actions = verified.steps.map { $0.action.playerAction }
        guard replay(actions, draft: draft) else {
            return CandidateEvaluation(result: nil, diagnostic: ConstructionCandidateDiagnostic(strategy: strategy, paletteSize: paletteSize, goal: goal, gizmosConsidered: considered, gizmosPlaced: placed, status: "rejected", rejectionReason: "independent replay failed", solverStatesExpanded: analysis.expandedStates, solverDuration: analysis.elapsedTime, termination: .verificationFailure, fidelity: fidelity))
        }
        let result = Result(draft: draft, verification: .verified(solutionSteps: actions.count), pieceCount: pieceCount, recoloredCells: 0, solution: actions, layoutCount: 0, fidelity: fidelity, strategy: strategy, evaluatedCandidates: evaluated)
        return CandidateEvaluation(result: result, diagnostic: ConstructionCandidateDiagnostic(strategy: strategy, paletteSize: paletteSize, goal: goal, gizmosConsidered: considered, gizmosPlaced: placed, status: "verified", rejectionReason: nil, solverStatesExpanded: analysis.expandedStates, solverDuration: analysis.elapsedTime, termination: analysis.termination, fidelity: fidelity))
    }

    private static func withDiagnostics(_ result: Result, diagnostics: ConstructionDiagnostics, evaluatedCandidates: Int? = nil) -> Result {
        Result(draft: result.draft, verification: result.verification, pieceCount: result.pieceCount, recoloredCells: result.recoloredCells, solution: result.solution, layoutCount: result.layoutCount, fidelity: result.fidelity, strategy: result.strategy, evaluatedCandidates: evaluatedCandidates ?? result.evaluatedCandidates, diagnostics: diagnostics)
    }

    private static func betterResult(_ lhs: Result, _ rhs: Result) -> Bool {
        let lm = lhs.fidelity ?? ArtworkFidelityMetrics(originalOccupiedCells: 0, addedOccupiedCells: Int.max, removedOccupiedCells: Int.max, recoloredCells: Int.max, silhouetteOverlap: 0, perceptualColorDifference: Double.greatestFiniteMagnitude, preservedNegativeSpaces: 0, originalNegativeSpaces: 0)
        let rm = rhs.fidelity ?? lm
        if lm.geometryChanges != rm.geometryChanges { return lm.geometryChanges < rm.geometryChanges }
        if lm.recoloredCells != rm.recoloredCells { return lm.recoloredCells < rm.recoloredCells }
        return lm.perceptualColorDifference < rm.perceptualColorDifference
    }

    static func rankCandidates(_ candidates: [Result]) -> [Result] {
        candidates.sorted(by: betterResult)
    }

    /// Plays a solution on a fresh game; true only if it ends on the goal.
    static func replay(_ actions: [PlayerAction], draft: LevelEditorDraft) -> Bool {
        let game = draft.makeGame()
        for action in actions {
            game.handle(action)
        }
        return game.isComplete
    }

    // MARK: - Staircase layout

    /// Every way to fit a staircase (tops rising one row per column) into
    /// the picture, with the cost of the recoloring each would need.
    static func staircaseLayouts(for art: ArtworkGrid) -> [Staircase] {
        // The staircase needs one column per row. Extra background columns
        // (up to the editor's width limit) give it room to run beside the
        // picture instead of through it.
        let spare = LevelEditorDraft.maxWidth - art.width
        let needed = max(0, art.height - art.width)
        guard needed <= spare else { return [] }
        var variants: [(ArtworkGrid, Int)] = []
        var seen = Set<[Int]>()
        for extra in Set([needed, min(spare, needed + art.height / 2), spare]).sorted() {
            for left in Set([0, extra / 2, extra]).sorted() {
                guard seen.insert([extra, left]).inserted else { continue }
                let variant = extra == 0 ? art : padded(art, left: left, right: extra - left)
                variants.append((variant, extra))
            }
        }
        let backdrop = backdropColor(for: art, preferred: art.cells.compactMap { $0 }.first ?? LevelColor(hex: "#8E99A6"))
        var layouts: [Staircase] = []
        for (variant, extra) in variants {
            let w = variant.width, h = variant.height
            for direction in [1, -1] {
                for start in 0..<w {
                    let end = start + direction * (h - 1)
                    guard (0..<w).contains(end) else { continue }
                    if var layout = staircase(in: variant, start: start, direction: direction, backdrop: backdrop) {
                        // A wider board means more walking; only widen when it
                        // spares the picture.
                        layout.cost += Double(extra) * 1.5
                        layouts.append(layout)
                    }
                }
            }
        }
        return layouts
    }

    private static func padded(_ art: ArtworkGrid, left: Int, right: Int) -> ArtworkGrid {
        let backdrop = art.cells.compactMap { $0 }.first ?? LevelColor(hex: "#8E99A6")
        let fill = backdropColor(for: art, preferred: backdrop)
        var result = ArtworkGrid(width: art.width + left + right, height: art.height)
        for y in 0..<art.height {
            for x in 0..<result.width {
                let sx = x - left
                result[x, y] = (0..<art.width).contains(sx) ? art[sx, y] : fill
            }
        }
        return result
    }

    private static func backdropColor(for art: ArtworkGrid, preferred: LevelColor) -> LevelColor {
        // The backdrop is the most common color along the outer edge.
        var counts: [LevelColor: Int] = [:]
        for x in 0..<art.width {
            if let c = art[x, 0] { counts[c, default: 0] += 1 }
            if let c = art[x, art.height - 1] { counts[c, default: 0] += 1 }
        }
        for y in 0..<art.height {
            if let c = art[0, y] { counts[c, default: 0] += 1 }
            if let c = art[art.width - 1, y] { counts[c, default: 0] += 1 }
        }
        return counts.max { $0.value < $1.value }?.key ?? preferred
    }

    private static func staircase(in art: ArtworkGrid, start: Int, direction: Int, backdrop: LevelColor) -> Staircase? {
        let w = art.width, h = art.height
        let tops = (0..<h).map { i in (h - 1 - i) * w + (start + direction * i) }
        // Cells that must stay pushed in so the climber has room.
        var forbidden = Set<Int>()
        for i in 0..<h {
            let x = start + direction * i, row = h - 1 - i
            if row - 1 >= 0 { forbidden.insert((row - 1) * w + x) }
            if row - 2 >= 0 { forbidden.insert((row - 2) * w + x) }
        }
        let topSet = Set(tops)
        var best: Staircase?
        // The column under each stair top, reserved for that stair in the
        // last strategy so a stair can never be cut off by another one.
        let columnBelow: [Set<Int>] = (0..<h).map { i in
            let x = start + direction * i
            return Set(((h - 1 - i)..<h).map { $0 * w + x })
        }
        // Lay tall stairs first or short stairs first, or keep each stair in
        // its own column (always possible); keep the cheapest.
        let strategies: [([Int], Bool)] = [
            (Array((0..<h).reversed()), false), (Array(0..<h), false), (Array((0..<h).reversed()), true)
        ]
        for (order, reserveColumns) in strategies {
            var working = art
            var taken = Set<Int>()
            var stairs = Array(repeating: [Int](), count: h)
            var cost = 0.0
            var recolored = 0
            var failed = false
            for i in order {
                let top = tops[i]
                var blocked = forbidden.union(taken).union(topSet.subtracting([top]))
                if reserveColumns {
                    for j in 0..<h where j != i { blocked.formUnion(columnBelow[j]) }
                }
                guard let path = cheapestPillar(from: top, in: working, avoiding: blocked, backdrop: backdrop) else {
                    failed = true
                    break
                }
                for cell in path.cells where working.cells[cell] != path.color {
                    working.cells[cell] = path.color
                    recolored += 1
                }
                cost += path.cost
                stairs[i] = path.cells
                taken.formUnion(path.cells)
            }
            if failed { continue }
            if best == nil || cost < best!.cost {
                best = Staircase(art: working, stairs: stairs, tops: tops, cost: cost, recolored: recolored, direction: direction)
            }
        }
        return best
    }

    /// The least-damaging connected path from a stair top down to the floor
    /// row, all of one color (recoloring cells along the way if needed).
    private static func cheapestPillar(
        from top: Int,
        in art: ArtworkGrid,
        avoiding blocked: Set<Int>,
        backdrop: LevelColor
    ) -> (cells: [Int], color: LevelColor, cost: Double)? {
        let w = art.width, h = art.height
        guard let topColor = art.cells[top] else { return nil }
        var colorChoices = [topColor]
        // The column's own most common color is another sensible choice.
        let column = top % w
        var counts: [LevelColor: Int] = [:]
        for y in (top / w)..<h { if let c = art[column, y] { counts[c, default: 0] += 1 } }
        if let common = counts.max(by: { $0.value < $1.value })?.key, !colorChoices.contains(common) { colorChoices.append(common) }
        if !colorChoices.contains(backdrop) { colorChoices.append(backdrop) }

        var best: (cells: [Int], color: LevelColor, cost: Double)?
        for color in colorChoices {
            func stepCost(_ cell: Int) -> Double {
                guard let existing = art.cells[cell] else { return 50 }
                guard existing != color else { return 0.01 }
                // Painting over the subject hurts the picture far more than
                // painting over the background.
                let weight = existing == backdrop ? 1.0 : 4.0
                return weight * (1 + 20 * existing.perceptualDistance(to: color))
            }
            var distance = [Int: Double]()
            var previous = [Int: Int]()
            var queue: [(Double, Int)] = [(stepCost(top), top)]
            distance[top] = stepCost(top)
            var reached: Int?
            while !queue.isEmpty {
                queue.sort { $0.0 > $1.0 }
                let (d, cell) = queue.removeLast()
                if d > distance[cell] ?? .infinity { continue }
                if cell / w == h - 1 { reached = cell; break }
                let x = cell % w, y = cell / w
                // Prefer going down; sideways is allowed, never back up.
                for (nx, ny) in [(x, y + 1), (x - 1, y), (x + 1, y)] where nx >= 0 && nx < w && ny < h {
                    let n = ny * w + nx
                    guard !blocked.contains(n) else { continue }
                    let nd = d + stepCost(n) + (ny == y ? 0.05 : 0)
                    if nd < distance[n] ?? .infinity {
                        distance[n] = nd
                        previous[n] = cell
                        queue.append((nd, n))
                    }
                }
            }
            guard let end = reached else { continue }
            var cells = [end]
            var cursor = end
            while let p = previous[cursor] { cells.append(p); cursor = p }
            let total = distance[end]!
            if best == nil || total < best!.cost { best = (cells, color, total) }
        }
        return best
    }

    /// Stair pieces first, then the rest of the picture split into
    /// decorative pieces.
    static func pieceIDs(for layout: Staircase, decorativePieceSize: Int, seed: UInt64) -> [Int?] {
        var rest = layout.art
        for stair in layout.stairs { for cell in stair { rest.cells[cell] = nil } }
        var ids = partition(rest, maxPieceSize: decorativePieceSize, horizontalBias: true, seed: seed)
        var next = (ids.compactMap { $0 }.max() ?? -1) + 1
        for stair in layout.stairs {
            for cell in stair { ids[cell] = next }
            next += 1
        }
        return ids
    }

    /// Pull every stair piece out one step from the floor, then climb.
    static func solution(for layout: Staircase, level: Level) -> [PlayerAction] {
        let w = layout.art.width
        var actions: [PlayerAction] = []
        var column = w / 2      // where the game starts the player
        var depth = 2
        func walk(to target: Int) {
            if depth != 2 { actions.append(.move(.down)); depth = 2 }
            while column < target { actions.append(.move(.right)); column += 1 }
            while column > target { actions.append(.move(.left)); column -= 1 }
        }
        for stair in layout.stairs {
            guard let floorCell = stair.first(where: { $0 / w == layout.art.height - 1 }) else { continue }
            walk(to: floorCell % w)
            actions.append(.move(.up)); depth = 1
            actions += [.grab, .pull, .releaseGrab]
            depth = 2
        }
        let firstColumn = layout.tops[0] % w
        walk(to: firstColumn)
        actions.append(.move(.up))      // blocked by the pulled stair: just faces the wall
        actions.append(.jump)           // onto the first stair
        let sideways: GridDirection = layout.direction > 0 ? .right : .left
        for _ in 1..<layout.tops.count {
            actions.append(.move(sideways))  // blocked by the next stair: turns to face it
            actions.append(.jump)
        }
        // The flag is collected by walking onto it.
        actions += [.move(.up), .move(.down)]
        return actions
    }

    // MARK: - Layout helpers

    /// Keeps the art inside the editor's size limits.
    static func fitted(_ art: ArtworkGrid) -> ArtworkGrid {
        let width = min(max(art.width, LevelEditorDraft.minWidth), LevelEditorDraft.maxWidth)
        let height = min(max(art.height, LevelEditorDraft.minHeight), LevelEditorDraft.maxHeight)
        if width == art.width && height == art.height { return art }
        if art.width <= width && art.height <= height {
            // Pad narrow art: center horizontally, keep it on the floor.
            var padded = ArtworkGrid(width: width, height: height)
            let offsetX = (width - art.width) / 2
            let offsetY = height - art.height
            for y in 0..<art.height {
                for x in 0..<art.width { padded[x + offsetX, y + offsetY] = art[x, y] }
            }
            return padded
        }
        return art.resampled(width: width, height: height)
    }

    /// Fills empty cells with a neutral color that contrasts with the art.
    static func withBackdrop(_ art: ArtworkGrid) -> ArtworkGrid {
        let candidates = [
            LevelColor(hex: "#D9D4C7"), LevelColor(hex: "#8E99A6"),
            LevelColor(hex: "#4A5361"), LevelColor(hex: "#B9C7B0")
        ]
        let used = art.distinctColors
        let backdrop = candidates.max { lhs, rhs in
            let l = used.map { lhs.perceptualDistance(to: $0) }.min() ?? 1
            let r = used.map { rhs.perceptualDistance(to: $0) }.min() ?? 1
            return l < r
        } ?? candidates[0]
        var filled = art
        for index in filled.cells.indices where filled.cells[index] == nil {
            filled.cells[index] = backdrop
        }
        return filled
    }

    /// Builds the level from a piece assignment, giving neighbouring pieces
    /// different shades so each stays its own piece.
    static func makeLevel(from art: ArtworkGrid, pieceIDs: [Int?], paletteLimit: Int? = nil) -> (Level, Int) {
        let pieceCount = (pieceIDs.compactMap { $0 }.max() ?? -1) + 1
        var pieceColor = Array(repeating: LevelColor(red: 0, green: 0, blue: 0), count: pieceCount)
        var pieceBase = Array(repeating: LevelColor(red: 0, green: 0, blue: 0), count: pieceCount)
        for index in art.cells.indices {
            if let id = pieceIDs[index], let color = art.cells[index] { pieceBase[id] = color }
        }

        // Neighbouring pieces (any color) must end up with different final colors,
        // otherwise they would merge into one piece.
        var neighbors = Array(repeating: Set<Int>(), count: pieceCount)
        for y in 0..<art.height {
            for x in 0..<art.width {
                guard let id = pieceIDs[y * art.width + x] else { continue }
                for (nx, ny) in [(x + 1, y), (x, y + 1)] where nx < art.width && ny < art.height {
                    if let other = pieceIDs[ny * art.width + nx], other != id {
                        neighbors[id].insert(other)
                        neighbors[other].insert(id)
                    }
                }
            }
        }
        var assigned = Array(repeating: false, count: pieceCount)
        for id in 0..<pieceCount {
            let taken = Set(neighbors[id].filter { assigned[$0] }.map { pieceColor[$0] })
            let options = shadeOffsets.map { pieceBase[id].shaded(by: $0) }
            pieceColor[id] = options.first { !taken.contains($0) } ?? options[0]
            assigned[id] = true
        }

        var level = Level(width: art.width, height: art.height)
        var palette: [LevelColor] = []
        if let paletteLimit {
            let limit = max(1, min(paletteLimit, 14))
            for color in pieceBase where !palette.contains(color) && palette.count < limit {
                palette.append(color)
            }
            for color in pieceColor where !palette.contains(color) && palette.count < limit {
                palette.append(color)
            }
            if palette.isEmpty { palette = [LevelColor.legacy[0]] }
        }
        for y in 0..<art.height {
            for x in 0..<art.width {
                guard let id = pieceIDs[y * art.width + x] else { continue }
                let color = pieceColor[id]
                let mappedColor = paletteLimit == nil
                    ? color
                    : (palette.min { $0.perceptualDistance(to: color) < $1.perceptualDistance(to: color) } ?? color)
                let colorIndex = LevelColorPalette.index(of: mappedColor, in: &palette)
                level.setCell(x: x, y: y, cell: .block(colorIndex: colorIndex))
            }
        }
        level.palette = palette.isEmpty ? LevelColor.legacy : palette
        // Count the pieces the game will actually see.
        var seen = Set<Int>()
        var groups = 0
        for index in level.cells.indices where level.cells[index].isOccupied && !seen.contains(index) {
            groups += 1
            for cell in level.connectedGroup(atX: index % level.width, y: index / level.width) {
                if let i = level.index(x: cell.x, y: cell.y) { seen.insert(i) }
            }
        }
        return (level, groups)
    }

    /// Splits every same-color area into compact pieces. Seeds are spread out
    /// (farthest-point), then grown together; with `horizontalBias` vertical
    /// steps cost more, which favours flat pieces that make good ledges.
    static func partition(
        _ art: ArtworkGrid,
        maxPieceSize: Int,
        horizontalBias: Bool,
        seed: UInt64
    ) -> [Int?] {
        var rng = SplitMix64(seed: seed)
        var pieceIDs = Array<Int?>(repeating: nil, count: art.cells.count)
        var regionOf = Array(repeating: -1, count: art.cells.count)
        var nextPiece = 0
        var regionCount = 0
        for start in art.cells.indices where art.cells[start] != nil && regionOf[start] < 0 {
            // Flood the same-color region.
            let color = art.cells[start]
            var region: [Int] = []
            var stack = [start]
            regionOf[start] = regionCount
            while let index = stack.popLast() {
                region.append(index)
                let x = index % art.width, y = index / art.width
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                where nx >= 0 && nx < art.width && ny >= 0 && ny < art.height {
                    let n = ny * art.width + nx
                    if regionOf[n] < 0 && art.cells[n] == color {
                        regionOf[n] = regionCount
                        stack.append(n)
                    }
                }
            }
            regionCount += 1
            let k = max(1, Int((Double(region.count) / Double(max(1, maxPieceSize))).rounded(.up)))
            if k == 1 {
                for index in region { pieceIDs[index] = nextPiece }
                nextPiece += 1
                continue
            }
            let members = Set(region)
            // Farthest-point seeds within the region (by grid distance).
            var seeds = [region[Int(rng.next() % UInt64(region.count))]]
            while seeds.count < k {
                let next = region.max { lhs, rhs in
                    seeds.map { gridDistance($0, lhs, art.width) }.min()! < seeds.map { gridDistance($0, rhs, art.width) }.min()!
                }!
                if seeds.contains(next) { break }
                seeds.append(next)
            }
            // Multi-source Dijkstra growth keeps every piece connected.
            var owner = [Int: Int]()
            var cost = [Int: Int]()
            var frontier: [(cost: Int, cell: Int, owner: Int)] = seeds.enumerated().map { (0, $0.element, $0.offset) }
            var sizes = Array(repeating: 0, count: seeds.count)
            while !frontier.isEmpty {
                frontier.sort { $0.cost == $1.cost ? $0.owner < $1.owner : $0.cost > $1.cost }
                let item = frontier.removeLast()
                if owner[item.cell] != nil { continue }
                owner[item.cell] = item.owner
                sizes[item.owner] += 1
                let x = item.cell % art.width, y = item.cell / art.width
                let steps = [(x - 1, y, 2), (x + 1, y, 2), (x, y - 1, horizontalBias ? 5 : 2), (x, y + 1, horizontalBias ? 5 : 2)]
                for (nx, ny, stepCost) in steps where nx >= 0 && nx < art.width && ny >= 0 && ny < art.height {
                    let n = ny * art.width + nx
                    guard members.contains(n), owner[n] == nil else { continue }
                    // Growing pieces get slightly more expensive so sizes stay balanced.
                    let newCost = item.cost + stepCost + sizes[item.owner] / max(1, maxPieceSize)
                    if let known = cost[n], known <= newCost { continue }
                    cost[n] = newCost
                    frontier.append((newCost, n, item.owner))
                }
            }
            for index in region {
                pieceIDs[index] = nextPiece + (owner[index] ?? 0)
            }
            nextPiece += seeds.count
        }
        return pieceIDs
    }

    private static func gridDistance(_ a: Int, _ b: Int, _ width: Int) -> Int {
        abs(a % width - b % width) + abs(a / width - b / width)
    }
}

/// Small deterministic random number generator so variations are repeatable.
nonisolated struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
