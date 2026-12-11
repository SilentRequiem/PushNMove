import Foundation
import Testing
@testable import PushNMove

@MainActor
struct PuzzleSolvabilityTests {
    @Test func solverDiscoversAndVerifiesFirstTrainingLevel() {
        let game = LevelCatalog.makeGame(for: 1)
        let result = solve(game, expanded: 20_000, seconds: 5)
        guard case .verifiedSolvable(let solution) = result.status else {
            Issue.record("Expected verified solution, got \(result.termination)")
            return
        }
        #expect(!solution.steps.isEmpty)
        #expect(result.termination == .solved)
    }

    @Test(arguments: [2, 3])
    func solverDiscoversConnectedAndSidewaysTrainingSolutions(levelID: Int) {
        let result = solve(LevelCatalog.makeGame(for: levelID), expanded: 50_000, seconds: 10)
        guard case .verifiedSolvable(let solution) = result.status else {
            Issue.record("Level \(levelID) was not solved: \(result.termination)")
            return
        }
        #expect(!solution.steps.isEmpty)
    }

    @Test func solverStateDistinguishesFacingGrabAndDepths() {
        let base = PuzzleSolverState(
            column: 1, depth: 2, elevation: 0, facing: .up,
            grabbedCellIndex: nil, grabFace: nil, groupDepths: [0, 1],
            reachedRaisedFlagByWalking: false, isComplete: false
        )
        #expect(base != replacing(base, facing: .left))
        #expect(base != replacing(base, grabbed: 2, face: .front))
        #expect(base != replacing(base, depths: [0, 2]))
        #expect(Set([base, replacing(base, facing: .left)]).count == 2)
    }

    @Test func disconnectedSameColorCellsHaveSeparateGroups() {
        var level = Level(width: 3, height: 2)
        level.setCell(x: 0, y: 0, cell: .block(colorIndex: 1))
        level.setCell(x: 2, y: 0, cell: .block(colorIndex: 1))
        level.setCell(x: 1, y: 1, cell: .block(colorIndex: 2))
        let definition = PuzzleImmutableDefinition(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .up),
            goal: LevelGoal(column: 0, depth: 1, elevation: 2)
        )
        #expect(definition.groups.count == 3)
        #expect(definition.cellGroupIndices[0] != definition.cellGroupIndices[2])
    }

    @Test func invalidPuzzleDoesNotBeginSearch() {
        let level = Level(width: 3, height: 2)
        let result = PuzzleSolvabilitySolver().solve(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .up),
            goal: LevelGoal(column: 1, depth: 1, elevation: 2),
            configuration: quickConfiguration(expanded: 100, seconds: 1)
        )
        #expect(result.termination == .invalid)
        #expect(result.expandedStates == 0)
    }

    @Test func nodeBudgetProducesInconclusiveResult() {
        let game = LevelCatalog.makeGame(for: 1)
        let result = solve(game, expanded: 1, seconds: 5)
        #expect(result.status == .inconclusive)
        #expect(result.termination == .nodeLimit)
    }

    @Test func solutionLengthBoundIsReportedAsInconclusive() {
        let game = LevelCatalog.makeGame(for: 1)
        var configuration = quickConfiguration(expanded: 20_000, seconds: 5)
        configuration.maximumSolutionLength = 1
        let result = PuzzleSolvabilitySolver().solve(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            configuration: configuration
        )
        #expect(result.status == .inconclusive)
        #expect(result.termination == .solutionLengthLimit)
    }

    @Test func authoritativeAdapterRejectsIneffectiveAction() {
        let game = LevelCatalog.makeGame(for: 1)
        let definition = PuzzleImmutableDefinition(level: game.level, start: game.player, goal: game.goal!)
        let adapter = PuzzleGameplaySimulationAdapter(definition: definition)
        #expect(adapter.transition(from: definition.initialState(), action: .release) == nil)
    }

    @Test func adapterCapturesManholeTraversal() {
        var level = Level(width: 5, height: 4)
        level.setCell(x: 1, y: 3, cell: .block(colorIndex: 1, pullDepth: 2))
        level.setCell(x: 3, y: 1, cell: .block(colorIndex: 2, pullDepth: 2))
        level.manholes = [
            Manhole(column: 1, row: 3, colorIndex: 1),
            Manhole(column: 3, row: 1, colorIndex: 1)
        ]
        let definition = PuzzleImmutableDefinition(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 1, facing: .up),
            goal: LevelGoal(column: 4, depth: 1, elevation: 4)
        )
        let next = PuzzleGameplaySimulationAdapter(definition: definition)
            .transition(from: definition.initialState(), action: .jump)
        #expect(next?.column == 3)
        #expect(next?.elevation == 3)
    }

    @Test func adapterCapturesPulloutSwitchActivation() {
        var level = Level(width: 5, height: 3)
        level.setCell(x: 1, y: 2, cell: .block(colorIndex: 0, pullDepth: 1))
        level.setCell(x: 3, y: 2, cell: .block(colorIndex: 1))
        level.pulloutSwitches = [PulloutSwitch(column: 1, row: 2, colorIndex: 1)]
        let definition = PuzzleImmutableDefinition(
            level: level,
            start: PlayerState(column: 1, depth: 2, elevation: 0, facing: .up),
            goal: LevelGoal(column: 4, depth: 1, elevation: 3)
        )
        let next = PuzzleGameplaySimulationAdapter(definition: definition)
            .transition(from: definition.initialState(), action: .jump)
        #expect(next?.groupDepths.contains(3) == true)
    }

    @Test func adapterCapturesResetSwitchActivation() {
        var level = Level(width: 5, height: 2)
        level.setCell(x: 2, y: 1, cell: .block(colorIndex: 1, pullDepth: 3))
        level.setCell(x: 4, y: 0, cell: .block(colorIndex: 4, pullDepth: 2))
        level.resetSwitches = [ResetSwitch(column: 2, depth: 4)]
        let definition = PuzzleImmutableDefinition(
            level: level,
            start: PlayerState(column: 1, depth: 4, elevation: 0, facing: .right),
            goal: LevelGoal(column: 4, depth: 1, elevation: 2)
        )
        let next = PuzzleGameplaySimulationAdapter(definition: definition)
            .transition(from: definition.initialState(), action: .jump)
        #expect(next?.groupDepths.allSatisfy { $0 == 0 } == true)
    }

    @Test func incorrectSolutionFailsIndependentReplay() {
        let game = LevelCatalog.makeGame(for: 1)
        let definition = PuzzleImmutableDefinition(level: game.level, start: game.player, goal: game.goal!)
        let initial = definition.initialState()
        let incorrect = [PuzzleSolutionStep(index: 1, action: .move(.left), expectedState: initial)]
        #expect(PuzzleGameplaySimulationAdapter(definition: definition).verify(incorrect) == nil)
    }

    @Test func deterministicSearchReconstructsSameActions() {
        let game = LevelCatalog.makeGame(for: 1)
        let first = solve(game, expanded: 20_000, seconds: 5)
        let second = solve(game, expanded: 20_000, seconds: 5)
        guard case .verifiedSolvable(let a) = first.status,
              case .verifiedSolvable(let b) = second.status else {
            Issue.record("Expected both searches to solve"); return
        }
        #expect(a.steps.map(\.action) == b.steps.map(\.action))
    }

    @Test func timeBudgetProducesInconclusiveResult() {
        let game = LevelCatalog.makeGame(for: 1)
        let result = solve(game, expanded: 20_000, seconds: 0)
        #expect(result.status == .inconclusive)
        #expect(result.termination == .timeLimit)
    }

    @Test func solverDoesNotModifyActiveGame() {
        let game = LevelCatalog.makeGame(for: 1)
        let level = game.level
        let player = game.player
        _ = solve(game, expanded: 20_000, seconds: 5)
        #expect(game.level == level)
        #expect(game.player == player)
        #expect(game.moveCount == 0)
    }

    @Test func imageGeneratedDraftCanBeAnalyzed() {
        let source = ImagePixelBuffer(
            width: 8, height: 8,
            pixels: Array(repeating: ImagePixel(red: 220, green: 62, blue: 65, alpha: 255), count: 64)
        )
        let generated = ImagePuzzleGenerator().generate(from: source, settings: ImagePuzzleSettings())
        let game = generated.draft.makeGame()
        let result = solve(game, expanded: 500, seconds: 1)
        #expect(result.termination != .invalid)
    }

    @Test func nativeAndQRRoundTripsRetainSolverFingerprint() throws {
        let draft = LevelEditorDraft()
        let saved = SavedCustomLevel(id: UUID(), name: "Solver", level: draft.level, goalColumn: draft.goalColumn, savedAt: Date())
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved)).makeDraft().makeGame()
        let qr = try LevelShareCodec.decode(LevelShareCodec.encode(saved)).makeDraft().makeGame()
        let nativeFingerprint = PuzzleImmutableDefinition(level: native.level, start: native.player, goal: native.goal!).fingerprint
        let qrFingerprint = PuzzleImmutableDefinition(level: qr.level, start: qr.player, goal: qr.goal!).fingerprint
        #expect(nativeFingerprint == qrFingerprint)
    }

    @Test func editorAnalysisInvalidatesAfterDraftChange() async {
        var draft = LevelEditorDraft()
        let model = PuzzleSolvabilityViewModel()
        model.analyze(draft)
        draft.apply(.red, x: 0, y: 0)
        model.invalidate()
        try? await Task.sleep(for: .milliseconds(50))
        #expect(model.status == .notChecked)
        #expect(model.result == nil)
    }

    @Test func cancelledWorkerReturnsCancelled() async {
        let game = LevelCatalog.makeGame(for: 1)
        let level = game.level
        let start = game.player
        let goal = game.goal!
        var configuration = PuzzleSearchPreset.extended.configuration
        configuration.maximumExpandedStates = 200_000
        let task = Task.detached {
            PuzzleSolvabilitySolver().solve(
                level: level,
                start: start,
                goal: goal,
                configuration: configuration
            )
        }
        task.cancel()
        let result = await task.value
        #expect(result.status == .cancelled)
        #expect(result.termination == .cancelled)
    }

    @Test func layeredAnalyzerReplaysKnownAndPersistedRoutes() {
        let game = LevelCatalog.makeGame(for: 1)
        let searched = solve(game, expanded: 20_000, seconds: 5)
        guard case .verifiedSolvable(let solution) = searched.status else {
            Issue.record("Expected a source solution")
            return
        }
        let analyzer = PuzzleSolvabilityAnalyzer()
        let known = analyzer.analyze(
            level: game.level, start: game.player, goal: game.goal!,
            configuration: PuzzleSearchPreset.quick.configuration,
            knownSolution: solution
        )
        #expect(known.provenance == .knownConstructedSolution)
        #expect(known.expandedStates == 0)

        let persisted = analyzer.analyze(
            level: game.level, start: game.player, goal: game.goal!,
            configuration: PuzzleSearchPreset.quick.configuration,
            persistedActions: solution.steps.map(\.action)
        )
        #expect(persisted.provenance == .verifiedCache)
        #expect(persisted.termination == .solved)
    }

    @Test func persistedRouteFingerprintInvalidatesAfterRelevantPuzzleChange() {
        let game = LevelCatalog.makeGame(for: 1)
        var changedLevel = game.level
        changedLevel.resetSwitches.append(ResetSwitch(column: 0, depth: 4))
        let original = PuzzleImmutableDefinition(
            level: game.level, start: game.player, goal: game.goal!
        ).fingerprint
        let changed = PuzzleImmutableDefinition(
            level: changedLevel, start: game.player, goal: game.goal!
        ).fingerprint
        #expect(original != changed)
    }

    @Test func searchPresetsExposeRequestedBudgetsAndMemoryBounds() {
        #expect(PuzzleSearchPreset.quick.configuration.maximumDuration == 2)
        #expect(PuzzleSearchPreset.thorough.configuration.maximumDuration == 15)
        #expect(PuzzleSearchPreset.extended.configuration.maximumDuration == 60)
        let unlimited = PuzzleSearchPreset.unlimited.configuration
        #expect(unlimited.maximumDuration.isInfinite)
        #expect(unlimited.maximumExpandedStates > 0)
        #expect(unlimited.maximumVisitedStates > 0)
        #expect(unlimited.maximumFrontierStates > 0)
    }

    @Test func staircasePlannerDeclinesIntermediateGoal() {
        let game = LevelCatalog.makeGame(for: 1)
        let goal = LevelGoal(column: game.goal!.column, depth: game.goal!.depth, elevation: 1)
        #expect(StaircaseRoutePlanner.route(
            level: game.level, player: game.player, grabbedTarget: nil, goal: goal
        ) == nil)
    }

    @Test func benchmarkRepresentativePuzzles() {
        let ids = [1, 2, 3, 32, 37, 42, 47]
        for id in ids {
            let game = LevelCatalog.makeGame(for: id)
            let result = solve(game, expanded: 10_000, seconds: 2)
            let length: Int
            if case .verifiedSolvable(let solution) = result.status {
                length = solution.steps.count
            } else {
                length = -1
            }
            let groups = PuzzleImmutableDefinition(level: game.level, start: game.player, goal: game.goal!).groups.count
            print("AI02_BENCH catalog-\(id) \(game.level.width)x\(game.level.height) groups=\(groups) expanded=\(result.expandedStates) visited=\(result.visitedStates) seconds=\(result.elapsedTime) result=\(result.termination.rawValue) length=\(length)")
        }

        var settings = ImagePuzzleSettings()
        settings.gridWidth = 8
        settings.gridHeight = 8
        let source = ImagePixelBuffer(width: 8, height: 8, pixels: Array(repeating: ImagePixel(red: 54, green: 118, blue: 210, alpha: 255), count: 64))
        let generated = ImagePuzzleGenerator().generate(from: source, settings: settings).draft.makeGame()
        let generatedResult = solve(generated, expanded: 10_000, seconds: 2)
        print("AI02_BENCH image-simple 8x8 expanded=\(generatedResult.expandedStates) visited=\(generatedResult.visitedStates) seconds=\(generatedResult.elapsedTime) result=\(generatedResult.termination.rawValue)")

        var maximum = Level(width: 16, height: 16)
        for x in 0..<16 { maximum.setCell(x: x, y: 15, cell: .block(colorIndex: UInt8(x % 5))) }
        maximum.setCell(x: 8, y: 0, cell: .block(colorIndex: 4))
        let maximumGame = GameState(level: maximum, start: PlayerState(column: 8, depth: 2, elevation: 0, facing: .up), goal: LevelGoal(column: 8, depth: 1, elevation: 16))
        let maximumResult = solve(maximumGame, expanded: 10_000, seconds: 2)
        print("AI02_BENCH maximum-16x16 expanded=\(maximumResult.expandedStates) visited=\(maximumResult.visitedStates) seconds=\(maximumResult.elapsedTime) result=\(maximumResult.termination.rawValue)")
        #expect(ids.count == 7)
    }

    private func solve(_ game: GameState, expanded: Int, seconds: TimeInterval) -> PuzzleSolvabilityResult {
        PuzzleSolvabilitySolver().solve(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            configuration: quickConfiguration(expanded: expanded, seconds: seconds)
        )
    }

    private func quickConfiguration(expanded: Int, seconds: TimeInterval) -> PuzzleSearchConfiguration {
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumExpandedStates = expanded
        configuration.maximumDuration = seconds
        return configuration
    }

    private func replacing(
        _ state: PuzzleSolverState,
        facing: GridDirection? = nil,
        grabbed: Int? = nil,
        face: BlockContactFace? = nil,
        depths: [UInt8]? = nil
    ) -> PuzzleSolverState {
        PuzzleSolverState(
            column: state.column, depth: state.depth, elevation: state.elevation,
            facing: facing ?? state.facing,
            grabbedCellIndex: grabbed ?? state.grabbedCellIndex,
            grabFace: face ?? state.grabFace,
            groupDepths: depths ?? state.groupDepths,
            reachedRaisedFlagByWalking: state.reachedRaisedFlagByWalking,
            isComplete: state.isComplete
        )
    }
}
