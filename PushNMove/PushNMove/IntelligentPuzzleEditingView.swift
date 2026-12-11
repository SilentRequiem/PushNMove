import SwiftUI

struct IntelligentPuzzleEditingView: View {
    let original: LevelEditorDraft
    let onAccept: (LevelEditorDraft) -> Void
    @State private var request = ""
    @State private var plan: SmartEditPlan?
    @State private var candidate: IntelligentEditCandidate?
    @State private var errorMessage: String?
    @State private var isWorking = false
    @State private var searchPreset: PuzzleSearchPreset = .quick
    @State private var showsDetails = false
    @State private var worker: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SmartEditPromptSection(
                request: $request,
                isWorking: isWorking,
                onPreview: propose,
                onCancel: cancel,
                onExample: { request = $0 }
            )
            Picker("Verification effort", selection: $searchPreset) {
                ForEach([PuzzleSearchPreset.quick, .thorough, .extended]) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            if let plan { SmartEditPlanSummary(plan: plan) }
            if isWorking { ProgressView("Building and verifying preview…") }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let candidate {
                SmartEditCandidateView(
                    candidate: candidate,
                    showsDetails: $showsDetails,
                    onApply: {
                        onAccept(candidate.proposed)
                        self.candidate = nil
                        plan = nil
                    },
                    onReject: {
                        self.candidate = nil
                        plan = nil
                    },
                    onRegenerate: propose
                )
            }
        }
        .onDisappear(perform: cancel)
        .accessibilityElement(children: .contain)
    }

    private func propose() {
        cancel()
        let text = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            errorMessage = "Describe the puzzle or edit you want to preview."
            return
        }
        let interpreted = SmartEditPlanInterpreter().interpret(text, in: original)
        plan = interpreted
        candidate = nil
        errorMessage = nil
        guard !interpreted.operations.isEmpty else {
            errorMessage = interpreted.unsupported.first ?? "That request is not supported offline."
            return
        }
        isWorking = true
        let source = original
        let configuration = searchPreset.configuration
        worker = Task {
            let result = await Task.detached(priority: .userInitiated) {
                await IntelligentPuzzleEditingEngine().candidate(
                    for: interpreted,
                    original: source,
                    configuration: configuration
                )
            }.value
            guard !Task.isCancelled else { return }
            isWorking = false
            switch result {
            case .success(let value): candidate = value
            case .failure(let error): errorMessage = error.message
            }
            worker = nil
        }
    }

    private func cancel() {
        worker?.cancel()
        worker = nil
        isWorking = false
    }
}

private struct SmartEditPromptSection: View {
    @Binding var request: String
    let isWorking: Bool
    let onPreview: () -> Void
    let onCancel: () -> Void
    let onExample: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Smart Edit").font(.headline)
            TextField("Describe a puzzle or several compatible changes", text: $request, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Smart Edit request")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    example("Yellow banana, flag left, easy")
                    example("Red heart with two blue manholes")
                    example("Move the goal three rows lower")
                }
            }
            HStack {
                Button("Preview", action: onPreview)
                    .buttonStyle(.borderedProminent)
                    .disabled(isWorking || request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if isWorking { Button("Cancel", action: onCancel).buttonStyle(.bordered) }
            }
        }
    }

    private func example(_ value: String) -> some View {
        Button(value) { onExample(value) }
            .buttonStyle(.bordered)
            .controlSize(.small)
    }
}

private struct SmartEditPlanSummary: View {
    let plan: SmartEditPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Interpreted Plan").font(.subheadline.bold())
            ForEach(Array(plan.understood.enumerated()), id: \.offset) { _, item in
                Label(item, systemImage: "checkmark")
            }
            ForEach(Array(plan.unsupported.enumerated()), id: \.offset) { _, item in
                Label(item, systemImage: "questionmark")
                    .foregroundStyle(.orange)
            }
        }
        .font(.caption)
    }
}

private struct SmartEditCandidateView: View {
    let candidate: IntelligentEditCandidate
    @Binding var showsDetails: Bool
    let onApply: () -> Void
    let onReject: () -> Void
    let onRegenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SmartEditPreview(title: "Before", draft: candidate.original)
                SmartEditPreview(title: "After", draft: candidate.proposed)
            }
            verificationLabel
            Text("The current draft remains unchanged until Apply.")
                .font(.caption)
                .foregroundStyle(.secondary)
            DisclosureGroup("Verification Details", isExpanded: $showsDetails) {
                Text("Changed cells: \(candidate.changedCells.count)")
                Text(candidate.summary)
            }
            .font(.caption)
            ViewThatFits {
                HStack { actionButtons }
                VStack(alignment: .leading) { actionButtons }
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder private var actionButtons: some View {
        Button("Apply", action: onApply).buttonStyle(.borderedProminent)
        Button("Regenerate", action: onRegenerate).buttonStyle(.bordered)
        Button("Cancel", action: onReject).buttonStyle(.bordered)
    }

    private var verificationLabel: some View {
        Group {
            switch candidate.solvability {
            case .verifiedSolvable(let solution):
                Label("Verified playable in \(solution.steps.count) actions", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            case .invalidPuzzle:
                Label("Invalid puzzle configuration", systemImage: "xmark.octagon")
                    .foregroundStyle(.red)
            case .inconclusive:
                Label("Search limit reached; preview is unverified", systemImage: "hourglass")
                    .foregroundStyle(.orange)
            default:
                Label("Structurally valid but unverified", systemImage: "questionmark.diamond")
                    .foregroundStyle(.orange)
            }
        }
        .font(.caption)
    }
}

private struct SmartEditPreview: View {
    let title: String
    let draft: LevelEditorDraft

    var body: some View {
        VStack {
            Text(title).font(.caption.bold())
            GeneratedPuzzlePreview(draft: draft).frame(height: 120)
        }
        .frame(maxWidth: .infinity)
    }
}
