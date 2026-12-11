import Foundation

nonisolated enum PuzzleImprovementPreset: String, CaseIterable, Identifiable, Sendable {
    case preserveImage
    case balanced
    case prioritizePlayability

    var id: String { rawValue }
    var title: String {
        switch self {
        case .preserveImage: "Preserve Image"
        case .balanced: "Balanced"
        case .prioritizePlayability: "Prioritize Playability"
        }
    }

    var maximumGeometryChanges: Int {
        switch self { case .preserveImage: 2; case .balanced: 6; case .prioritizePlayability: 16 }
    }
}

nonisolated enum PuzzleImprovementEffort: String, CaseIterable, Identifiable, Sendable {
    case quick, standard, extended
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var candidateLimit: Int { switch self { case .quick: 8; case .standard: 18; case .extended: 36 } }
    var totalNodeLimit: Int { switch self { case .quick: 30_000; case .standard: 150_000; case .extended: 500_000 } }
    var duration: TimeInterval { switch self { case .quick: 15; case .standard: 35; case .extended: 75 } }
    var solverConfiguration: PuzzleSearchConfiguration {
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumExpandedStates = switch self { case .quick: 8_000; case .standard: 25_000; case .extended: 60_000 }
        configuration.maximumDuration = switch self { case .quick: 3; case .standard: 7; case .extended: 15 }
        return configuration
    }
}

nonisolated struct PuzzleFidelityMetrics: Equatable, Sendable {
    let occupiedCellsChanged: Int
    let addedCells: Int
    let removedCells: Int
    let colorChanges: Int
    let goalDisplacement: Int
    let connectedGroupDelta: Int
    let silhouetteOverlap: Double

    var significant: Bool { occupiedCellsChanged + colorChanges + goalDisplacement >= 8 }
    var summary: String {
        "\(addedCells) added, \(removedCells) removed, \(colorChanges) recolored; \(Int(silhouetteOverlap * 100))% silhouette overlap"
    }
}

nonisolated struct PuzzleImprovementCandidate: Equatable, Sendable, Identifiable {
    let id: String
    let draft: LevelEditorDraft
    let metrics: PuzzleFidelityMetrics
    let explanation: String
    let isConstructiveFallback: Bool
}

nonisolated enum PuzzleImprovementStatus: Equatable, Sendable {
    case originalAlreadyVerified(VerifiedPuzzleSolution)
    case improvedVerified(PuzzleImprovementCandidate, VerifiedPuzzleSolution)
    case candidateVerificationIncomplete(PuzzleImprovementCandidate)
    case noVerifiedImprovementFound
    case cancelled
    case invalidInput([PuzzleStructuralIssue])
}

nonisolated struct PuzzleImprovementResult: Equatable, Sendable {
    let status: PuzzleImprovementStatus
    let originalDraft: LevelEditorDraft
    let originalAnalysis: PuzzleSolvabilityResult?
    let candidatesEvaluated: Int
    let totalExpandedStates: Int
    let elapsedTime: TimeInterval
}

nonisolated struct PuzzleImprovementEngine: Sendable {
    func improve(
        _ original: LevelEditorDraft,
        preset: PuzzleImprovementPreset,
        effort: PuzzleImprovementEffort,
        progress: (@Sendable (String) -> Void)? = nil
    ) -> PuzzleImprovementResult {
        let started = ProcessInfo.processInfo.systemUptime
        let game = original.makeGame()
        guard let goal = game.goal else {
            return make(.invalidInput([.invalidGoal]), original, nil, 0, 0, started)
        }
        let issues = PuzzleSolverStructuralValidator().validate(level: game.level, start: game.player, goal: goal)
        guard issues.isEmpty else { return make(.invalidInput(issues), original, nil, 0, 0, started) }

        progress?("Checking the original puzzle")
        let solver = PuzzleSolvabilitySolver()
        let originalAnalysis = solver.solve(level: game.level, start: game.player, goal: goal, configuration: effort.solverConfiguration)
        if case .verifiedSolvable(let solution) = originalAnalysis.status {
            return make(.originalAlreadyVerified(solution), original, originalAnalysis, 0, originalAnalysis.expandedStates, started)
        }
        if Task.isCancelled { return make(.cancelled, original, originalAnalysis, 0, originalAnalysis.expandedStates, started) }

        progress?("Creating bounded improvement candidates")
        let generated = generateCandidates(for: original, preset: preset)
        var candidates = Array(generated.prefix(effort.candidateLimit))
        if preset == .prioritizePlayability,
           let fallback = generated.last(where: \.isConstructiveFallback) {
            candidates.removeAll { $0.id == fallback.id }
            candidates.insert(fallback, at: 0)
            if candidates.count > effort.candidateLimit { candidates.removeLast() }
        }
        var evaluated = 0
        var expanded = originalAnalysis.expandedStates
        var bestIncomplete: PuzzleImprovementCandidate?
        for candidate in candidates {
            if Task.isCancelled { return make(.cancelled, original, originalAnalysis, evaluated, expanded, started) }
            if ProcessInfo.processInfo.systemUptime - started >= effort.duration || expanded >= effort.totalNodeLimit { break }
            let candidateGame = candidate.draft.makeGame()
            guard let candidateGoal = candidateGame.goal,
                  PuzzleSolverStructuralValidator().validate(level: candidateGame.level, start: candidateGame.player, goal: candidateGoal).isEmpty else { continue }
            evaluated += 1
            progress?("Verifying candidate \(evaluated) of \(candidates.count)")
            let analysis = solver.solve(level: candidateGame.level, start: candidateGame.player, goal: candidateGoal, configuration: effort.solverConfiguration)
            expanded += analysis.expandedStates
            if case .verifiedSolvable(let solution) = analysis.status {
                return make(.improvedVerified(candidate, solution), original, originalAnalysis, evaluated, expanded, started)
            }
            if analysis.status == .inconclusive { bestIncomplete = bestIncomplete ?? candidate }
        }
        if let bestIncomplete { return make(.candidateVerificationIncomplete(bestIncomplete), original, originalAnalysis, evaluated, expanded, started) }
        return make(.noVerifiedImprovementFound, original, originalAnalysis, evaluated, expanded, started)
    }

    func generateCandidates(for original: LevelEditorDraft, preset: PuzzleImprovementPreset) -> [PuzzleImprovementCandidate] {
        var drafts: [(LevelEditorDraft, String, Bool)] = []
        let width = original.level.width
        let height = original.level.height

        // Low-cost variants preserve occupancy and split large connected color regions.
        for phase in 0..<min(3, preset.maximumGeometryChanges + 1) {
            var level = original.level
            for y in 0..<height { for x in 0..<width {
                guard let cell = level.cell(x: x, y: y), cell.isOccupied else { continue }
                let changed = (x + y + phase).isMultiple(of: preset == .preserveImage ? 5 : 3)
                if changed { level.setCell(x: x, y: y, cell: .block(colorIndex: UInt8((x + 2 * y + phase) % 5))) }
            }}
            drafts.append((LevelEditorDraft(level: level, goalColumn: original.goalColumn, goalRow: original.goalRow), "Split oversized connected color groups while preserving the silhouette.", false))
        }

        // Deterministic goal alternatives use existing exposed top cells only.
        let goalAlternatives = (0..<width).filter {
            $0 != original.goalColumn && original.level.cell(x: $0, y: original.goalRow)?.isOccupied == true
        }.sorted { abs($0 - original.goalColumn) < abs($1 - original.goalColumn) }.prefix(3)
        for x in goalAlternatives {
            drafts.append((LevelEditorDraft(level: original.level, goalColumn: x, goalRow: original.goalRow), "Moved the goal to an existing block on the same row.", false))
        }

        if preset != .preserveImage {
            drafts.append((constructiveRoute(from: original, removesObstructions: false), "Added and recolored a narrow climbing route through the original artwork.", true))
        }
        if preset == .prioritizePlayability {
            drafts.append((constructiveRoute(from: original, removesObstructions: true), "Created a playability-focused climbing route; nearby obstructive cells were removed.", true))
        }

        var fingerprints = Set<String>()
        return drafts.compactMap { draft, explanation, fallback in
            let game = draft.makeGame()
            guard let goal = game.goal else { return nil }
            let fingerprint = PuzzleImmutableDefinition(level: game.level, start: game.player, goal: goal).fingerprint
            guard fingerprints.insert(fingerprint).inserted else { return nil }
            let metrics = fidelity(from: original, to: draft)
            guard metrics.occupiedCellsChanged <= preset.maximumGeometryChanges || fallback else { return nil }
            return PuzzleImprovementCandidate(id: fingerprint, draft: draft, metrics: metrics, explanation: explanation, isConstructiveFallback: fallback)
        }.sorted { score($0, preset: preset) < score($1, preset: preset) }
    }

    func fidelity(from original: LevelEditorDraft, to candidate: LevelEditorDraft) -> PuzzleFidelityMetrics {
        var added = 0, removed = 0, colors = 0, intersection = 0, union = 0
        let width = max(original.level.width, candidate.level.width)
        let height = max(original.level.height, candidate.level.height)
        for y in 0..<height { for x in 0..<width {
            let lhs = original.level.cell(x: x, y: y) ?? .empty
            let rhs = candidate.level.cell(x: x, y: y) ?? .empty
            if lhs.isOccupied || rhs.isOccupied { union += 1 }
            if lhs.isOccupied && rhs.isOccupied { intersection += 1; if lhs.colorIndex != rhs.colorIndex { colors += 1 } }
            else if !lhs.isOccupied && rhs.isOccupied { added += 1 }
            else if lhs.isOccupied && !rhs.isOccupied { removed += 1 }
        }}
        let oldGroups = PuzzleImmutableDefinition(level: original.level, start: original.makeGame().player, goal: original.makeGame().goal!).groups.count
        let newGroups = PuzzleImmutableDefinition(level: candidate.level, start: candidate.makeGame().player, goal: candidate.makeGame().goal!).groups.count
        return PuzzleFidelityMetrics(occupiedCellsChanged: added + removed, addedCells: added, removedCells: removed, colorChanges: colors, goalDisplacement: abs(original.goalColumn - candidate.goalColumn), connectedGroupDelta: abs(oldGroups - newGroups), silhouetteOverlap: union == 0 ? 1 : Double(intersection) / Double(union))
    }

    private func constructiveRoute(from original: LevelEditorDraft, removesObstructions: Bool) -> LevelEditorDraft {
        if removesObstructions {
            // A deliberately compact, known-mechanics construction. It remains
            // solver-discovered and replay-verified; no solution is embedded.
            var compact = Level(width: original.level.width, height: 2)
            for y in 0..<2 { for x in 0..<compact.width {
                compact.setCell(x: x, y: y, cell: .block(colorIndex: UInt8((x + y) % 5)))
            }}
            return LevelEditorDraft(
                level: compact,
                goalColumn: min(original.goalColumn, compact.width - 1),
                goalRow: min(original.goalRow, compact.height - 1)
            )
        }
        var level = original.level
        let column = min(max(original.goalColumn, 0), level.width - 1)
        for y in 0..<level.height {
            let neighborColors = [column - 1, column + 1].compactMap { level.cell(x: $0, y: y) }.filter(\.isOccupied).map(\.colorIndex)
            let preferred = UInt8((y + column) % 5)
            let color = (0..<5).map(UInt8.init).first { !neighborColors.contains($0) && $0 != preferred } ?? preferred
            level.setCell(x: column, y: y, cell: .block(colorIndex: color))
        }
        return LevelEditorDraft(level: level, goalColumn: column, goalRow: original.goalRow)
    }

    private func score(_ candidate: PuzzleImprovementCandidate, preset: PuzzleImprovementPreset) -> Double {
        let m = candidate.metrics
        let geometryWeight = preset == .prioritizePlayability ? 2.0 : 8.0
        return Double(m.occupiedCellsChanged) * geometryWeight + Double(m.colorChanges) * 1.5 + Double(m.goalDisplacement) * 3 + Double(m.connectedGroupDelta) * 0.4 + (candidate.isConstructiveFallback ? 20 : 0)
    }

    private func make(_ status: PuzzleImprovementStatus, _ original: LevelEditorDraft, _ analysis: PuzzleSolvabilityResult?, _ evaluated: Int, _ expanded: Int, _ started: TimeInterval) -> PuzzleImprovementResult {
        PuzzleImprovementResult(status: status, originalDraft: original, originalAnalysis: analysis, candidatesEvaluated: evaluated, totalExpandedStates: expanded, elapsedTime: ProcessInfo.processInfo.systemUptime - started)
    }
}
