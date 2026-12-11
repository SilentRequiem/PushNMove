import SwiftUI

/// "Create from Text" routes typed descriptions through native Image Playground;
/// explicit SpriteLibrary pictures share the same independently verified puzzle builder.
struct TextPuzzleGeneratorView: View {
    let onAccept: (LevelEditorDraft) -> Void
    let onPlay: (LevelEditorDraft) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var promptFocused: Bool
    @State private var prompt = ""
    @State private var match: TextSpriteMatcher.Match?
    @State private var variation = 0
    @State private var puzzle: GeneratedPicturePuzzle?
    @State private var isGenerating = false
    @State private var note: String?
    @State private var generationToken = UUID()
    @State private var constructionEffort: ConstructionEffort = .quick
    @State private var preservation: ArtworkPreservationPreference = .balanced
    @State private var intelligenceDiagnostics: IntelligenceDiagnostics?
    @State private var generatedArtwork: ArtworkGrid?
    @State private var generationTask: Task<Void, Never>?
    @State private var artworkPromptOptions = PuzzleArtworkPromptOptions()
    @State private var preferredStyle: PuzzleArtworkStylePreference = .illustration
    @State private var showingImagePlayground = false
    @State private var approvedImageHandoffInFlight = false
    @State private var generationStartedAt = Date()
    private let availability = FoundationModelsAvailability.current()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    promptSection
                    artworkSettingsSection
                    constructionSettingsSection
                    generateButtonSection
                    pictureChooser
                    if let puzzle {
                        GeneratedPuzzleResultView(
                            title: resultTitle,
                            puzzle: puzzle,
                            note: note,
                            intelligenceDiagnostics: intelligenceDiagnostics,
                            onAnotherLayout: { variation += 1; rebuild() },
                            onPlay: { onPlay(puzzle.draft); dismiss() },
                            onEdit: { onAccept(puzzle.draft); dismiss() }
                        )
                    } else if let note {
                        Text(note)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding()
                            .pnmCard()
                        if let intelligenceDiagnostics {
                            IntelligenceDiagnosticsPanel(diagnostics: intelligenceDiagnostics)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(PushNMovePalette.background.ignoresSafeArea())
            .navigationTitle("Create from Text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onDisappear {
                // Native Image Playground may dismiss its sheet immediately after approval.
                // Keep the approved handoff alive until conversion/construction finishes.
                if !approvedImageHandoffInFlight {
                    generationTask?.cancel()
                    generationTask = nil
                    generationToken = UUID()
                    isGenerating = false
                }
            }
            .sheet(isPresented: $showingImagePlayground) {
                ImagePlaygroundArtworkSheet(
                    prompt: PuzzleArtworkPromptBuilder.make(userDescription: prompt, options: artworkPromptOptions),
                    preferredStyle: preferredStyle,
                    onImageData: handleImagePlaygroundImage,
                    onCancel: handleImagePlaygroundCancellation,
                    onTransferFailure: handleImagePlaygroundTransferFailure
                )
            }
        }
    }

    private var resultTitle: String {
        guard let match, let sprite = SpriteLibrary.sprite(id: match.spriteID) else { return "Puzzle" }
        if let color = match.colorName { return "\(color.capitalized) \(sprite.name)" }
        return sprite.name
    }

    private var promptSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Describe a picture").font(.headline)
            TextField("e.g. a blue cat", text: $prompt, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused($promptFocused)
                .lineLimit(1...4)
                .submitLabel(.go)
                .onSubmit(generate)
            Text("Every typed description opens Apple Image Playground. Presets remain available in the picture gallery below.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if availability.isAvailable {
                Label("Apple Image Playground is available.", systemImage: "apple.intelligence")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Label("Image Playground is unavailable on this device; no artwork will be substituted.", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var artworkSettingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Artwork settings").font(.headline)
            settingRow("Grid resolution") {
                HStack {
                    Stepper("Width \(artworkPromptOptions.width)", value: $artworkPromptOptions.width, in: 3...16)
                    Stepper("Height \(artworkPromptOptions.height)", value: $artworkPromptOptions.height, in: 2...16)
                }
            }
            settingRow("Maximum colors") {
                Stepper("\(artworkPromptOptions.maximumColors) colors", value: $artworkPromptOptions.maximumColors, in: 2...12)
            }
            Toggle("Minimal or empty background", isOn: $artworkPromptOptions.removeBackground)
                .accessibilityLabel("Minimal or empty background")
            settingRow("Preferred Image Playground style") {
                Picker("Preferred Image Playground style", selection: $preferredStyle) {
                    ForEach(PuzzleArtworkStylePreference.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Preferred Image Playground style")
            }
        }
        .pnmCard()
    }

    private var constructionSettingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Construction settings").font(.headline)
            settingRow("Construction approach") {
                Picker("Construction approach", selection: $preservation) {
                    Text("Automatic / Prioritize Playability").tag(ArtworkPreservationPreference.balanced)
                    Text("Preserve Artwork").tag(ArtworkPreservationPreference.preserveArtwork)
                    Text("Artwork Only (Manual Construction)").tag(ArtworkPreservationPreference.artworkOnly)
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Construction approach")
            }
            if preservation != .artworkOnly {
                settingRow("Construction effort") {
                    Picker("Construction effort", selection: $constructionEffort) {
                        ForEach(ConstructionEffort.allCases, id: \.self) { effort in
                            Text(effort.title).tag(effort)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("Construction effort")
                }
            }
        }
        .pnmCard()
    }

    private var generateButtonSection: some View {
        Button(action: generate) {
            Label(isGenerating ? "Generating…" : "Generate Artwork", systemImage: "wand.and.stars")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(isGenerating || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityHint("Opens Apple Image Playground for the typed description")
    }

    private func settingRow<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pictureChooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Or pick a picture").font(.subheadline.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SpriteLibrary.all) { sprite in
                        Button {
                            promptFocused = false
                            match = TextSpriteMatcher.Match(spriteID: sprite.id, primaryColor: match?.primaryColor, colorName: match?.colorName, matchedWord: sprite.name)
                            variation = 0
                            note = nil
                            rebuild()
                        } label: {
                            VStack(spacing: 4) {
                                ArtworkPreview(artwork: sprite.artwork())
                                    .frame(width: 48, height: 48)
                                Text(sprite.name)
                                    .font(.caption2)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(width: 64)
                            .padding(6)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(match?.spriteID == sprite.id ? PushNMovePalette.accent.opacity(0.25) : PushNMovePalette.card)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(sprite.name)
                    }
                }
            }
        }
    }

    private func generate() {
        promptFocused = false
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TypedArtworkRequestRouter.route(text) != nil else { return }

        variation = 0
        match = nil
        puzzle = nil
        generatedArtwork = nil
        note = nil
        intelligenceDiagnostics = nil
        beginImagePlayground(for: text)
    }

    private func beginImagePlayground(for text: String) {
        generationTask?.cancel()
        let token = UUID()
        generationToken = token
        let enrichedPrompt = PuzzleArtworkPromptBuilder.make(userDescription: text, options: artworkPromptOptions)
        intelligenceDiagnostics = IntelligenceDiagnostics(
            originalRequest: text,
            understoodSubject: "User-approved Image Playground artwork",
            importantAttributes: [],
            enrichedArtworkPrompt: enrichedPrompt,
            selectedGenerationMethod: .imagePlayground,
            modelAvailability: availability.summary,
            gameplayConstraints: [],
            limitations: ImagePlaygroundAvailability.isAvailable ? [] : ["Image Playground is unavailable on this device."],
            lastCompletedStage: "availability"
        )
        guard ImagePlaygroundAvailability.isAvailable else {
            note = "Image Playground is unavailable on this device. No artwork was substituted. Use the picture gallery or try again on a supported device."
            intelligenceDiagnostics?.failedStage = PuzzleIntelligenceServiceStage.availability.rawValue
            isGenerating = false
            return
        }
        isGenerating = true
        generationStartedAt = Date()
        intelligenceDiagnostics?.lastCompletedStage = "openingImagePlayground"
        print("[ArtworkGeneration] stage=Opening Image Playground elapsed=0.00s")
        showingImagePlayground = true
        intelligenceDiagnostics?.lastCompletedStage = "waitingForArtworkApproval"
        print("[ArtworkGeneration] stage=Waiting for artwork approval elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
        _ = token
    }

    private func handleImagePlaygroundCancellation() {
        showingImagePlayground = false
        approvedImageHandoffInFlight = false
        isGenerating = false
        generationTask?.cancel()
        generationTask = nil
        intelligenceDiagnostics?.failedStage = PuzzleIntelligenceServiceStage.cancellation.rawValue
        note = "Image Playground was cancelled. No artwork was imported; your description is ready to try again."
        print("[ArtworkGeneration] stage=Cancelled")
    }

    private func handleImagePlaygroundTransferFailure(_ message: String) {
        showingImagePlayground = false
        approvedImageHandoffInFlight = false
        isGenerating = false
        generationTask = nil
        intelligenceDiagnostics?.failedStage = "receivingImage"
        note = message
        print("[ArtworkGeneration] stage=Receiving image failed: \(message)")
    }

    private func handleImagePlaygroundImage(_ data: Data) {
        approvedImageHandoffInFlight = true
        showingImagePlayground = false
        let token = generationToken
        let request = prompt
        let options = artworkPromptOptions
        let conversionLongSide = max(options.normalizedWidth, options.normalizedHeight)
        let conversionMaximumColors = options.normalizedMaximumColors
        let conversionRemoveBackground = options.removeBackground
        generationTask?.cancel()
        isGenerating = true
        intelligenceDiagnostics?.lastCompletedStage = "receivingImage"
        intelligenceDiagnostics?.artworkOutcome = "Image Playground artwork approved by the user."
        print("[ArtworkGeneration] stage=Receiving image elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
        generationTask = Task { @MainActor in
            do {
                intelligenceDiagnostics?.lastCompletedStage = "convertingArtwork"
                print("[ArtworkGeneration] stage=Converting artwork elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
                let artwork = try await Task.detached(priority: .userInitiated) {
                    let processor = ImagePuzzleImageProcessor()
                    let image = try processor.decode(data)
                    var settings = ArtworkConversionSettings()
                    settings.longSide = conversionLongSide
                    settings.maximumColors = conversionMaximumColors
                    settings.removeBackground = conversionRemoveBackground
                    return ArtworkImageConverter().convert(image, subjectMask: nil, settings: settings)
                }.value
                guard generationToken == token, !Task.isCancelled else {
                    if generationToken == token { isGenerating = false; approvedImageHandoffInFlight = false }
                    return
                }
                await constructPuzzle(from: artwork, route: .imagePlayground, token: token)
                intelligenceDiagnostics?.originalRequest = request
            } catch {
                guard generationToken == token else { return }
                note = "The approved Image Playground artwork could not be converted: \(error.localizedDescription)"
                intelligenceDiagnostics?.failedStage = PuzzleIntelligenceServiceStage.rasterization.rawValue
                isGenerating = false
                approvedImageHandoffInFlight = false
                generationTask = nil
                print("[ArtworkGeneration] stage=Converting artwork failed elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
            }
        }
    }

    @MainActor
    private func constructPuzzle(from artwork: ArtworkGrid, route: PuzzleGenerationRoute, token: UUID) async {
        guard generationToken == token, !Task.isCancelled else { return }
        generatedArtwork = artwork
        intelligenceDiagnostics?.lastCompletedStage = "convertingArtwork"
        print("[ArtworkGeneration] stage=Constructing puzzle elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
        intelligenceDiagnostics?.artworkOutcome = "Validated original artwork (\(artwork.occupiedCount) occupied cells)."
        var options = PlayablePuzzleBuilder.Options()
        options.effort = constructionEffort
        options.preservation = preservation
        let made = await Task.detached {
            GeneratedPicturePuzzle.make(from: artwork, variation: 0, builderOptions: options)
        }.value
        guard generationToken == token, !Task.isCancelled else {
            if generationToken == token { isGenerating = false; approvedImageHandoffInFlight = false }
            return
        }
        intelligenceDiagnostics?.lastCompletedStage = preservation == .artworkOnly ? "preparingPreview" : "verifyingSolvability"
        print("[ArtworkGeneration] stage=Preparing preview elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
        puzzle = made
        intelligenceDiagnostics?.selectedGenerationMethod = route
        intelligenceDiagnostics?.lastCompletedStage = "puzzleConstruction"
        intelligenceDiagnostics?.puzzleOutcome = made.isVerified ? "Independently verified" : made.build.verification.summary
        note = made.isVerified ? "Original artwork was converted and independently verified by the puzzle engine." : "Original artwork was created, but puzzle verification did not finish successfully."
        isGenerating = false
        approvedImageHandoffInFlight = false
        generationTask = nil
        print("[ArtworkGeneration] stage=Completed elapsed=\(Date().timeIntervalSince(generationStartedAt))s")
    }

    private func rebuild() {
        let artwork: ArtworkGrid
        if let generatedArtwork {
            artwork = generatedArtwork
        } else {
            guard let match, let sprite = SpriteLibrary.sprite(id: match.spriteID) else { return }
            artwork = sprite.artwork(primaryColor: match.primaryColor)
        }
        let token = UUID()
        generationToken = token
        isGenerating = true
        let selectedVariation = variation
        var builderOptions = PlayablePuzzleBuilder.Options()
        builderOptions.effort = constructionEffort
        builderOptions.preservation = preservation
        Task {
            let made = await Task.detached {
                GeneratedPicturePuzzle.make(from: artwork, variation: selectedVariation, builderOptions: builderOptions)
            }.value
            guard generationToken == token, !Task.isCancelled else { return }
            puzzle = made
            isGenerating = false
        }
    }
}

struct IntelligenceDiagnosticsPanel: View {
    let diagnostics: IntelligenceDiagnostics
    @State private var expanded = false

    var body: some View {
        DisclosureGroup("Intelligence diagnostics", isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Availability: \(diagnostics.modelAvailability)")
                Text("Last completed: \(diagnostics.lastCompletedStage)")
                if let failedStage = diagnostics.failedStage { Text("Failed stage: \(failedStage)") }
                Text("Route: \(diagnostics.selectedGenerationMethod.rawValue)")
                if diagnostics.correctionAttempts > 0 { Text("Correction attempts: \(diagnostics.correctionAttempts)") }
                if !diagnostics.artworkOutcome.isEmpty { Text("Artwork: \(diagnostics.artworkOutcome)") }
                if !diagnostics.puzzleOutcome.isEmpty { Text("Puzzle: \(diagnostics.puzzleOutcome)") }
                if !diagnostics.toolCalls.isEmpty { Text("Tools: \(diagnostics.toolCalls.joined(separator: ", "))") }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .font(.caption)
    }
}

/// Preview, verification label and actions shared by both generators.
struct GeneratedPuzzleResultView: View {
    let title: String
    let puzzle: GeneratedPicturePuzzle
    var note: String?
    var intelligenceDiagnostics: IntelligenceDiagnostics?
    let onAnotherLayout: () -> Void
    let onPlay: () -> Void
    let onEdit: () -> Void
    @State private var showingConstructionDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 14) { panels }
                VStack(alignment: .leading, spacing: 14) { panels }
            }
            if let note {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
            if let intelligenceDiagnostics {
                DisclosureGroup("Interpretation") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Request: \(intelligenceDiagnostics.originalRequest)")
                        Text("Subject: \(intelligenceDiagnostics.understoodSubject)")
                        if !intelligenceDiagnostics.importantAttributes.isEmpty { Text("Attributes: \(intelligenceDiagnostics.importantAttributes.joined(separator: ", "))") }
                        Text("Method: \(intelligenceDiagnostics.selectedGenerationMethod.rawValue)")
                        Text("Artwork: \(intelligenceDiagnostics.enrichedArtworkPrompt)")
                        if !intelligenceDiagnostics.limitations.isEmpty { Text("Limitations: \(intelligenceDiagnostics.limitations.joined(separator: "; "))") }
                        if !intelligenceDiagnostics.explicitRequirements.isEmpty { Text("Explicit: \(intelligenceDiagnostics.explicitRequirements.joined(separator: "; "))") }
                        if !intelligenceDiagnostics.unsupportedRequirements.isEmpty { Text("Unsupported: \(intelligenceDiagnostics.unsupportedRequirements.joined(separator: "; "))") }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            let verificationSummary = puzzle.isVerified
                ? "Verified solvable: the selected layout's solution was replayed successfully."
                : puzzle.build.verification.summary
            Label(
                verificationSummary,
                systemImage: puzzle.isVerified ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
            )
            .font(.callout)
            .foregroundStyle(puzzle.isVerified ? PushNMovePalette.accent : .orange)
            Text("\(puzzle.draft.level.width) × \(puzzle.draft.level.height), \(puzzle.build.pieceCount) pieces. Strategy: \(puzzle.build.strategy). Proposed \(puzzle.build.diagnostics.proposedCandidates), solver-checked \(puzzle.build.diagnostics.solverSubmittedCandidates), verified candidates: \(puzzle.build.diagnostics.verifiedCandidates).")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let fidelity = puzzle.build.fidelity {
                Text("Artwork changes: +\(fidelity.addedOccupiedCells), −\(fidelity.removedOccupiedCells), \(fidelity.recoloredCells) recolored; \(Int(fidelity.silhouetteOverlap * 100))% silhouette overlap.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            DisclosureGroup("Construction details", isExpanded: $showingConstructionDetails) {
                let diagnostics = puzzle.build.diagnostics
                let invalidCount = diagnostics.proposedCandidates - diagnostics.solverSubmittedCandidates
                VStack(alignment: .leading, spacing: 3) {
                    Text("Plans \\(diagnostics.candidatePlansConsidered); elapsed \\(diagnostics.elapsedTime, format: .number.precision(.fractionLength(2)))s")
                    Text("Solver-checked \\(diagnostics.solverSubmittedCandidates); verified \\(diagnostics.verifiedCandidates); timed out \\(diagnostics.timedOutCandidates)")
                    Text("Invalid \(invalidCount); replay rejected \(diagnostics.replayRejectedCandidates)")
                    Text("Gizmos placed \(diagnostics.candidates.map { $0.gizmosPlaced }.max() ?? 0)")
                    if let reason = diagnostics.fallbackReason { Text("Fallback: \(reason)") }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .font(.caption)
            HStack {
                Button(action: onPlay) { Label("Play", systemImage: "play.fill") }
                    .buttonStyle(.borderedProminent)
                Button(action: onEdit) { Label("Edit", systemImage: "square.and.pencil") }
                    .buttonStyle(.bordered)
                if puzzle.build.layoutCount > 1 {
                    Button(action: onAnotherLayout) { Label("Another Layout", systemImage: "shuffle") }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding()
        .pnmCard()
    }

    @ViewBuilder private var panels: some View {
        panel("Picture") {
            ArtworkPreview(artwork: puzzle.artwork)
        }
        panel("Puzzle") {
            GeneratedPuzzlePreview(draft: puzzle.draft)
        }
    }

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.bold())
            content()
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
        }
        .frame(maxWidth: .infinity)
    }
}

/// Draws pixel art cell by cell.
struct ArtworkPreview: View {
    let artwork: ArtworkGrid
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.92)))
            guard artwork.width > 0, artwork.height > 0 else { return }
            let cell = min(size.width / CGFloat(artwork.width), size.height / CGFloat(artwork.height))
            let ox = (size.width - cell * CGFloat(artwork.width)) / 2
            let oy = (size.height - cell * CGFloat(artwork.height)) / 2
            for y in 0..<artwork.height {
                for x in 0..<artwork.width {
                    guard let c = artwork[x, y] else { continue }
                    let rect = CGRect(x: ox + CGFloat(x) * cell, y: oy + CGFloat(y) * cell, width: cell, height: cell)
                    context.fill(Path(rect), with: .color(Color(red: Double(c.red) / 255, green: Double(c.green) / 255, blue: Double(c.blue) / 255)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
