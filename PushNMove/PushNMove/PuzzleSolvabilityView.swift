import Observation
import SwiftUI

@MainActor @Observable
final class PuzzleSolvabilityViewModel {
    var preset: PuzzleSearchPreset = .quick
    private(set) var status: PuzzleSolvabilityStatus = .notChecked
    private(set) var result: PuzzleSolvabilityResult?
    private(set) var progress: PuzzleSolverProgress?
    var revealsSolution = false

    private var analysisID = UUID()
    private var worker: Task<PuzzleSolvabilityResult, Never>?
    private var completionTask: Task<Void, Never>?
    private var verifiedCache: [String: PuzzleSolvabilityResult] = [:]
    private var cacheOrder: [String] = []

    func analyze(_ draft: LevelEditorDraft) {
        cancel(markCancelled: false)
        let game = draft.makeGame()
        guard let goal = game.goal else { return }
        let level = game.level
        let start = game.player
        let definition = PuzzleImmutableDefinition(level: level, start: start, goal: goal)
        if let cached = verifiedCache[definition.fingerprint] {
            result = cached
            status = cached.status
            return
        }

        let id = UUID()
        analysisID = id
        status = .analyzing
        result = nil
        progress = PuzzleSolverProgress(expandedStates: 0, visitedStates: 1, bestGoalDistance: .max)
        revealsSolution = false
        let configuration = preset.configuration
        let updateOnMain: @MainActor @Sendable (PuzzleSolverProgress) -> Void = { [weak self] update in
            guard let self, self.analysisID == id else { return }
            self.progress = update
        }
        let progressHandler: @Sendable (PuzzleSolverProgress) -> Void = { update in
            Task { @MainActor in
                updateOnMain(update)
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            PuzzleSolvabilitySolver().solve(
                level: level,
                start: start,
                goal: goal,
                configuration: configuration,
                progress: progressHandler
            )
        }
        worker = task
        completionTask = Task { [weak self] in
            let output = await task.value
            guard let self, self.analysisID == id else { return }
            self.result = output
            self.status = output.status
            self.progress = PuzzleSolverProgress(
                expandedStates: output.expandedStates,
                visitedStates: output.visitedStates,
                bestGoalDistance: output.diagnostics.bestGoalDistance
            )
            if case .verifiedSolvable = output.status {
                self.storeVerified(output, fingerprint: definition.fingerprint)
            }
            self.worker = nil
            self.completionTask = nil
        }
    }

    func invalidate() {
        cancel(markCancelled: false)
        status = .notChecked
        result = nil
        progress = nil
        revealsSolution = false
    }

    func cancel(markCancelled: Bool = true) {
        worker?.cancel()
        completionTask?.cancel()
        worker = nil
        completionTask = nil
        analysisID = UUID()
        if markCancelled && status == .analyzing { status = .cancelled }
    }

    private func storeVerified(_ result: PuzzleSolvabilityResult, fingerprint: String) {
        verifiedCache[fingerprint] = result
        cacheOrder.removeAll { $0 == fingerprint }
        cacheOrder.append(fingerprint)
        while cacheOrder.count > 8 {
            verifiedCache.removeValue(forKey: cacheOrder.removeFirst())
        }
    }
}

struct PuzzleSolvabilityPanel: View {
    let draft: LevelEditorDraft
    @Bindable var model: PuzzleSolvabilityViewModel
    @State private var showingDemonstration = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Solvability")
                .font(.headline)
            Text("Analysis uses cardinal Classic Button actions and verifies any solution in a fresh game simulation.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("Search effort", selection: $model.preset) {
                ForEach(PuzzleSearchPreset.allCases) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            PuzzleSolvabilityStatusView(status: model.status, result: model.result, progress: model.progress)
            HStack {
                if model.status == .analyzing {
                    Button("Cancel Analysis") { model.cancel() }
                        .buttonStyle(.bordered)
                        .accessibilityHint("Stops the on-device puzzle search")
                } else {
                    Button("Check Solvability") { model.analyze(draft) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!draft.canPlaytest)
                }
                if case .verifiedSolvable = model.status {
                    Button(model.revealsSolution ? "Hide Solution" : "Reveal Solution") {
                        model.revealsSolution.toggle()
                    }
                    .buttonStyle(.bordered)
                    Button("Watch Solution") { showingDemonstration = true }
                        .buttonStyle(.bordered)
                }
            }
            if model.revealsSolution,
               case .verifiedSolvable(let solution) = model.status {
                PuzzleSolutionSummary(solution: solution)
            }
        }
        .sheet(isPresented: $showingDemonstration) {
            if case .verifiedSolvable(let solution) = model.status {
                SolutionDemonstrationView(draft: draft, solution: solution)
            }
        }
        .onDisappear { model.cancel(markCancelled: false) }
    }
}

private struct PuzzleSolvabilityStatusView: View {
    let status: PuzzleSolvabilityStatus
    let result: PuzzleSolvabilityResult?
    let progress: PuzzleSolverProgress?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .foregroundStyle(color)
            if status == .analyzing, let progress {
                ProgressView()
                    .accessibilityLabel("Analyzing puzzle")
                Text("Expanded \(progress.expandedStates.formatted()) states; visited \(progress.visitedStates.formatted()).")
                    .font(.caption)
            } else if let result {
                Text("\(result.expandedStates.formatted()) expanded, \(result.visitedStates.formatted()) visited, \(result.elapsedTime.formatted(.number.precision(.fractionLength(2)))) seconds.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch status {
        case .notChecked: "Not checked — solvability is unknown"
        case .analyzing: "Analyzing on this device"
        case .invalidPuzzle: "Invalid puzzle definition"
        case .verifiedSolvable(let solution): "Verified solvable in \(solution.steps.count) solver actions"
        case .noSolutionFoundInSupportedModel: "No solution found in the supported cardinal model"
        case .inconclusive: "Inconclusive — search limit reached"
        case .cancelled: "Analysis cancelled"
        case .internalVerificationFailure: "Candidate solution failed independent verification"
        }
    }

    private var symbol: String {
        switch status {
        case .verifiedSolvable: "checkmark.seal.fill"
        case .invalidPuzzle, .internalVerificationFailure: "exclamationmark.triangle.fill"
        case .analyzing: "magnifyingglass"
        case .notChecked, .cancelled, .inconclusive, .noSolutionFoundInSupportedModel: "questionmark.diamond"
        }
    }

    private var color: Color {
        switch status {
        case .verifiedSolvable: .green
        case .invalidPuzzle, .internalVerificationFailure: .red
        case .analyzing: .blue
        case .notChecked, .cancelled, .inconclusive, .noSolutionFoundInSupportedModel: .orange
        }
    }
}

private struct PuzzleSolutionSummary: View {
    let solution: VerifiedPuzzleSolution

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Verified Solution")
                .font(.subheadline.bold())
            Text("Solver actions: \(solution.steps.count). Displayed game moves: \(solution.gameplayMoveCount).")
                .font(.caption)
            ForEach(solution.steps) { step in
                Text("\(step.index). \(step.action.instruction)")
                    .font(.caption)
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }
}
