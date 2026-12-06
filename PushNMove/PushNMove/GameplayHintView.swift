import SwiftUI

struct GameplayHintPanel: View {
    let snapshot: CurrentGameplaySnapshot?
    @Environment(\.dismiss) private var dismiss
    @State private var selectedLevel: HintLevel = .directional
    @State private var result: CurrentStateHintResult?
    @State private var isAnalyzing = false
    @State private var task: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                Section("Hint level") {
                    Picker("Hint level", selection: $selectedLevel) {
                        ForEach(HintLevel.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Button(isAnalyzing ? "Analyzing…" : "Request Hint") { request() }
                        .disabled(isAnalyzing || snapshot == nil)
                }
                Section("Guidance") {
                    if isAnalyzing {
                        ProgressView("Checking a verified route…")
                    } else if let result {
                        switch result {
                        case .available(let hint, let solution):
                            Label(hint.message, systemImage: hint.level == .exact ? "checkmark.seal.fill" : "lightbulb")
                            Text("Derived from a verified route of \(solution.steps.count) actions.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        case .unavailable(let message), .noRoute(let message):
                            Label(message, systemImage: "questionmark.diamond")
                                .foregroundStyle(.orange)
                        }
                    } else {
                        Text("Hints are based on the unchanged current gameplay snapshot.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Puzzle Hint")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onDisappear {
                task?.cancel()
            }
        }
    }

    private func request() {
        guard let snapshot else {
            result = .unavailable("Hints are unavailable for this level.")
            return
        }
        task?.cancel()
        isAnalyzing = true
        let requestedLevel = selectedLevel
        task = Task { @MainActor in
            let output = await Task.detached(priority: .userInitiated) {
                CurrentStateHintAnalyzer().analyze(snapshot, level: requestedLevel)
            }.value
            guard !Task.isCancelled else { return }
            result = output
            isAnalyzing = false
        }
    }
}
