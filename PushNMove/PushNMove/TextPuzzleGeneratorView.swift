import SwiftUI

struct TextPuzzleGeneratorView: View {
    let onAccept: (LevelEditorDraft) -> Void
    let onPlay: (LevelEditorDraft) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?
    @State private var prompt = "A pink flower with green leaves"
    @State private var width = 12
    @State private var height = 12
    @State private var difficulty: TextPuzzleDifficulty = .medium
    @State private var variation = 0
    @State private var result: TextPuzzleGenerationResult?
    @State private var isGenerating = false
    @State private var status = "Describe a subject to create an editable puzzle."
    private let availability = FoundationModelsAvailability.current()

    private enum Field: Hashable {
        case prompt
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Create from Text") {
                    TextField("Describe your puzzle", text: $prompt, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($focusedField, equals: .prompt)
                        .submitLabel(.done)
                        .onSubmit {
                            focusedField = nil
                        }
                    Text("Examples: “A black cat with bright green eyes”, “A blue butterfly”, “A mountain surrounded by trees and a lake”.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("Difficulty preference", selection: $difficulty) {
                        ForEach(TextPuzzleDifficulty.allCases) { Text($0.title).tag($0) }
                    }
                    Stepper("Width: \(width)", value: $width, in: LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth)
                    Stepper("Height: \(height)", value: $height, in: LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight)
                }

                Section("Generation method") {
                    Label(
                        availability.isAvailable ? "Foundation Models available" : "Procedural Text Generation",
                        systemImage: availability.isAvailable ? "apple.intelligence" : "gearshape.2"
                    )
                    .accessibilityLabel(availability.isAvailable ? "Foundation Models available" : "Procedural text generation fallback")
                    if !availability.isAvailable {
                        Text(availability.summary + ". The local procedural fallback remains available.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button(isGenerating ? "Generating…" : "Generate Puzzle") {
                        generate()
                    }
                    .disabled(isGenerating || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if isGenerating { ProgressView(status) }
                    else { Text(status).font(.caption).foregroundStyle(.secondary) }
                }

                if let result {
                    Section("Generated preview") {
                        if let draft = result.draft {
                            GeneratedPuzzlePreview(draft: draft)
                                .frame(height: 220)
                                .accessibilityLabel("Generated \(result.design.subject) puzzle preview")
                            Label(result.method.title, systemImage: "wand.and.stars")
                                .font(.caption)
                            Text(result.explanation).font(.caption)
                            HStack {
                                Button("Accept and Edit") { onAccept(draft); dismiss() }
                                    .buttonStyle(.borderedProminent)
                                Button("Play Puzzle") { onPlay(draft); dismiss() }
                                    .buttonStyle(.bordered)
                            }
                            HStack {
                                Button("Regenerate Variation") { variation += 1; generate() }
                                Button("Discard") { self.result = nil }
                            }
                            .buttonStyle(.bordered)
                        } else {
                            Label(result.explanation, systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Text to Puzzle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .keyboard) {
                    Button("Done") {
                        focusedField = nil
                    }
                }
            }
        }
    }

    private func generate() {
        focusedField = nil
        isGenerating = true
        status = "Interpreting prompt and verifying a bounded candidate…"
        let input = prompt
        let requestedWidth = width
        let requestedHeight = height
        let requestedDifficulty = difficulty
        let requestedVariation = variation
        Task { @MainActor in
            var design = TextPuzzlePromptParser().parse(
                input,
                width: requestedWidth,
                height: requestedHeight,
                difficulty: requestedDifficulty
            )
            var method: TextPuzzleGenerationMethod = .proceduralFallback
            #if canImport(FoundationModels)
            if availability.isAvailable, #available(iOS 26.0, *) {
                do {
                    design = try await FoundationModelsTextInterpreter().interpret(input)
                    method = .foundationModels
                } catch {
                    status = "Foundation Models unavailable for this request; using local fallback."
                }
            }
            #endif
            result = TextPuzzleGenerator().generate(
                design: design,
                method: method,
                variation: requestedVariation
            )
            status = result?.draft == nil
                ? "Prompt needs revision"
                : "Preview ready — review before accepting"
            isGenerating = false
        }
    }
}
