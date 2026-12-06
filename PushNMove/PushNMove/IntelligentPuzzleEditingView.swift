import SwiftUI

struct IntelligentPuzzleEditingView: View {
    let original: LevelEditorDraft
    let onAccept: (LevelEditorDraft) -> Void
    @State private var selectedAction: IntelligentEditAction = .improveSolvability
    @State private var request = ""
    @State private var candidate: IntelligentEditCandidate?
    @State private var errorMessage: String?
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Smart Edit").font(.headline)
            TextField("Describe a change, such as “make the leaves darker”", text: $request)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Natural-language smart edit request")
            Picker("Suggested action", selection: $selectedAction) {
                ForEach(IntelligentEditAction.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            HStack {
                Button("Propose Edit") { propose() }
                    .buttonStyle(.borderedProminent)
                    .disabled(isWorking)
                if candidate != nil {
                    Button("Reject") { candidate = nil }
                }
            }
            if isWorking { ProgressView("Analyzing candidate…") }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let candidate {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        preview("Original", candidate.original)
                        preview("Proposed", candidate.proposed)
                    }
                    Text(candidate.summary).font(.subheadline)
                    Text("\(candidate.changedCells.count) changed cells. The original draft remains unchanged until acceptance.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    switch candidate.solvability {
                    case .verifiedSolvable(let solution):
                        Label("Independently verified in \(solution.steps.count) actions", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    case .invalidPuzzle:
                        Label("Candidate is structurally invalid", systemImage: "xmark.octagon")
                            .foregroundStyle(.red)
                    default:
                        Label("Candidate is editable, but solver verification is incomplete", systemImage: "questionmark.diamond")
                            .foregroundStyle(.orange)
                    }
                    HStack {
                        Button("Accept Edit") { onAccept(candidate.proposed); self.candidate = nil }
                            .buttonStyle(.borderedProminent)
                        Button("Preview Solution") { }
                            .disabled(!isVerified(candidate.solvability))
                    }
                }
                .padding(10)
                .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func propose() {
        isWorking = true
        errorMessage = nil
        let transaction = request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? IntelligentPuzzleEditingEngine().transaction(for: selectedAction, draft: original)
            : IntelligentEditRequestParser().parse(request, in: original)
                ?? IntelligentPuzzleEditingEngine().transaction(for: selectedAction, draft: original)
        let result = IntelligentPuzzleEditingEngine().candidate(for: transaction, original: original)
        switch result {
        case .success(let candidate):
            self.candidate = candidate
        case .failure(let errors):
            self.candidate = nil
            errorMessage = "This edit cannot be applied: " + errors.errors.map(\.rawValue).joined(separator: ", ")
        }
        isWorking = false
    }

    private func preview(_ title: String, _ draft: LevelEditorDraft) -> some View {
        VStack {
            Text(title).font(.caption.bold())
            GeneratedPuzzlePreview(draft: draft).frame(height: 150)
        }
        .frame(maxWidth: .infinity)
    }

    private func isVerified(_ status: PuzzleSolvabilityStatus) -> Bool {
        if case .verifiedSolvable = status { return true }
        return false
    }
}
