import Observation
import SwiftUI

@MainActor @Observable
final class PuzzleImprovementViewModel {
    var preset: PuzzleImprovementPreset = .balanced
    var effort: PuzzleImprovementEffort = .quick
    private(set) var isImproving = false
    private(set) var progressMessage = "Ready to improve"
    private(set) var result: PuzzleImprovementResult?
    private var task: Task<Void, Never>?
    private var requestID = UUID()

    func improve(_ draft: LevelEditorDraft) {
        cancel(markCancelled: false)
        let id = UUID(); requestID = id; isImproving = true; result = nil
        progressMessage = "Checking possible solutions"
        let preset = preset, effort = effort
        let update: @Sendable (String) -> Void = { message in
            Task { @MainActor [weak self] in guard let self, self.requestID == id else { return }; self.progressMessage = message }
        }
        task = Task {
            let output = await Task.detached(priority: .userInitiated) {
                PuzzleImprovementEngine().improve(draft, preset: preset, effort: effort, progress: update)
            }.value
            guard requestID == id, !Task.isCancelled else { return }
            result = output; isImproving = false
            progressMessage = switch output.status {
            case .originalAlreadyVerified: "Original puzzle already verified"
            case .improvedVerified: "Improved puzzle independently verified"
            case .candidateVerificationIncomplete: "Candidate found; verification incomplete"
            case .noVerifiedImprovementFound: "No verified improvement found within limits"
            case .cancelled: "Improvement cancelled"
            case .invalidInput: "The draft is structurally invalid"
            }
        }
    }

    func cancel(markCancelled: Bool = true) {
        task?.cancel(); task = nil; requestID = UUID(); isImproving = false
        if markCancelled { progressMessage = "Improvement cancelled" }
    }

    func invalidate() { cancel(markCancelled: false); result = nil; progressMessage = "Ready to improve" }
}

struct PuzzleImprovementPanel: View {
    let original: LevelEditorDraft
    @Bindable var model: PuzzleImprovementViewModel
    let onAccept: (LevelEditorDraft) -> Void
    var onPlay: ((LevelEditorDraft) -> Void)? = nil
    @State private var showingDemo = false

    private var verifiedImprovement: (PuzzleImprovementCandidate, VerifiedPuzzleSolution)? {
        guard let result = model.result, case .improvedVerified(let candidate, let solution) = result.status else { return nil }
        return (candidate, solution)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Intelligent Improvement").font(.headline)
            Picker("Fidelity", selection: $model.preset) { ForEach(PuzzleImprovementPreset.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            Picker("Effort", selection: $model.effort) { ForEach(PuzzleImprovementEffort.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            if model.isImproving { ProgressView(model.progressMessage) } else { Label(model.progressMessage, systemImage: verifiedImprovement == nil ? "wand.and.stars" : "checkmark.seal.fill") }
            HStack {
                if model.isImproving { Button("Cancel Improvement") { model.cancel() } }
                else { Button("Improve Puzzle") { model.improve(original) }.buttonStyle(.borderedProminent) }
            }
            if let pair = verifiedImprovement {
                comparison(candidate: pair.0, solution: pair.1)
            } else if let result = model.result {
                details(result)
            }
        }
        .sheet(isPresented: $showingDemo) {
            if let pair = verifiedImprovement { SolutionDemonstrationView(draft: pair.0.draft, solution: pair.1) }
        }
        .onDisappear { model.cancel(markCancelled: false) }
    }

    private func comparison(candidate: PuzzleImprovementCandidate, solution: VerifiedPuzzleSolution) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { preview("Original", original); preview("Improved", candidate.draft) }
                VStack(spacing: 12) { preview("Original", original); preview("Improved", candidate.draft) }
            }
            Label("Verified solvable in \(solution.steps.count) actions", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
            Text(candidate.explanation).font(.subheadline)
            Text(candidate.metrics.summary).font(.caption).foregroundStyle(candidate.metrics.significant ? .orange : .secondary)
            if candidate.isConstructiveFallback { Label("Playability-focused alternative — acceptance required", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
            HStack {
                Button("Accept Improvement") { onAccept(candidate.draft) }.buttonStyle(.borderedProminent)
                Button("Reject") { model.invalidate() }.buttonStyle(.bordered)
                Button("Watch Solution") { showingDemo = true }.buttonStyle(.bordered)
                if let onPlay { Button("Play Puzzle") { onPlay(candidate.draft) }.buttonStyle(.bordered) }
            }
            DisclosureGroup("Technical Details") {
                if let result = model.result { Text("\(result.candidatesEvaluated) candidates, \(result.totalExpandedStates) expanded states, \(result.elapsedTime.formatted(.number.precision(.fractionLength(2)))) seconds.").font(.caption) }
            }
        }.padding(12).background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
    }

    private func preview(_ title: String, _ draft: LevelEditorDraft) -> some View {
        VStack { Text(title).font(.subheadline.bold()); GeneratedPuzzlePreview(draft: draft).frame(height: 180) }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private func details(_ result: PuzzleImprovementResult) -> some View {
        switch result.status {
        case .originalAlreadyVerified(let solution): Label("Original verified in \(solution.steps.count) actions; no changes made.", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
        case .candidateVerificationIncomplete: Label("A candidate exists, but search limits prevented verification.", systemImage: "questionmark.diamond").foregroundStyle(.orange)
        case .noVerifiedImprovementFound: Label("No verified improvement was found. The original may still be solvable with analog movement.", systemImage: "questionmark.diamond").foregroundStyle(.orange)
        case .cancelled: Text("Cancelled")
        case .invalidInput(let issues): Text("Invalid input: \(issues.map(\.rawValue).joined(separator: ", "))").foregroundStyle(.red)
        case .improvedVerified: EmptyView()
        }
    }
}
