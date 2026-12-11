import SwiftUI

/// What the game screen should load when it opens.
struct GameLaunch: Identifiable {
    enum Kind {
        case builtIn(Int)
        case saved(SavedCustomLevel)
        case draft(LevelEditorDraft)
        case tutorial
    }

    let id = UUID()
    let kind: Kind
}

/// The app's single navigation root: Home, gameplay, or the level editor.
/// Creation, settings, import, and saved-level lists remain contextual sheets.
struct AppRootView: View {
    enum Sheet: String, Identifiable, Equatable {
        case levels, create, imageGenerator, textGenerator, editor, myLevels, settings, importLevel
        var id: String { rawValue }
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var activeGame: GameLaunch?
    @State private var showingEditor = false
    @State private var returnToEditorAfterPlaytest = false
    @State private var sheet: Sheet?
    @State private var levelProgress = LevelProgress()
    @State private var customLevelLibrary = CustomLevelLibrary()
    @State private var controlPreferences = ControlPreferences()
    @State private var editorDraft = LevelEditorDraft()
    @State private var incomingSharedCode = ""
    @State private var incomingLevelFileData: Data?

    var body: some View {
        ZStack {
            PushNMovePalette.background.ignoresSafeArea()
            if showingEditor {
                LevelEditorView(
                    draft: $editorDraft,
                    library: customLevelLibrary,
                    onClose: {
                        returnToEditorAfterPlaytest = false
                        showingEditor = false
                    },
                    onPlaytest: { draft in
                        returnToEditorAfterPlaytest = true
                        launch(.draft(draft))
                    }
                )
                .transition(.opacity)
            } else if let game = activeGame {
                ContentView(
                    launch: game,
                    levelProgress: levelProgress,
                    customLevelLibrary: customLevelLibrary,
                    controlPreferences: controlPreferences,
                    onExit: {
                        if returnToEditorAfterPlaytest {
                            returnToEditorAfterPlaytest = false
                            showEditor()
                        } else {
                            activeGame = nil
                        }
                    },
                    onEditDraft: { draft in
                        editorDraft = draft
                        activeGame = nil
                        showEditor()
                    }
                )
                .id(game.id)
                .transition(.opacity)
            } else {
                HomeView(
                    progress: levelProgress,
                    savedLevelCount: customLevelLibrary.savedLevels.count,
                    onContinue: { launch(.builtIn(nextLevelToPlay)) },
                    continueLevelID: nextLevelToPlay,
                    onOpen: { present($0) },
                    onTutorial: { launch(.tutorial) }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: activeGame?.id)
        .preferredColorScheme(.dark)
        .tint(PushNMovePalette.accent)
        .sheet(item: $sheet) { sheet in
            sheetContent(sheet)
        }
        .onOpenURL(perform: handleOpenURL)
        .onAppear {
            MusicPlayer.shared.configure(
                enabled: controlPreferences.musicEnabled,
                volume: controlPreferences.musicVolume
            )
            MusicPlayer.shared.play(.menu)
        }
        .onChange(of: activeGame?.id) { _, id in
            // The game screen picks level or menu music itself while open.
            if id == nil { MusicPlayer.shared.play(.menu) }
        }
        .onChange(of: controlPreferences.musicEnabled) { _, _ in updateMusicSettings() }
        .onChange(of: controlPreferences.musicVolume) { _, _ in updateMusicSettings() }
        .onChange(of: scenePhase) { _, phase in
            MusicPlayer.shared.setAppActive(phase == .active)
        }
    }

    private func updateMusicSettings() {
        MusicPlayer.shared.configure(
            enabled: controlPreferences.musicEnabled,
            volume: controlPreferences.musicVolume
        )
    }

    /// The lowest-numbered level not yet cleared (or level 1 once all are).
    private var nextLevelToPlay: Int {
        LevelCatalog.levels.first { !levelProgress.isComplete($0.id) }?.id
            ?? LevelCatalog.levels.first?.id ?? 1
    }

    private func launch(_ kind: GameLaunch.Kind) {
        sheet = nil
        showingEditor = false
        activeGame = GameLaunch(kind: kind)
    }

    private func showEditor() {
        sheet = nil
        activeGame = nil
        showingEditor = true
    }

    /// Opens a sheet, waiting for any sheet that is already closing.
    private func present(_ next: Sheet) {
        if next == .editor {
            showEditor()
            return
        }
        guard sheet != nil else {
            sheet = next
            return
        }
        sheet = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            sheet = next
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .levels:
            LevelListView(progress: levelProgress) { id in launch(.builtIn(id)) }
        case .create:
            CreateMenuView { choice in present(choice) }
        case .imageGenerator:
            ImagePuzzleGeneratorView({ draft in
                editorDraft = draft
                showEditor()
            }, onPlay: { draft in
                launch(.draft(draft))
            })
        case .textGenerator:
            TextPuzzleGeneratorView { draft in
                editorDraft = draft
                showEditor()
            } onPlay: { draft in
                launch(.draft(draft))
            }
        case .editor:
            EmptyView()
        case .myLevels:
            SavedLevelsView(library: customLevelLibrary, actionLabel: "Play") { saved in
                launch(.saved(saved))
            }
        case .settings:
            ControlsAccessibilitySettingsView(preferences: controlPreferences)
        case .importLevel:
            LevelImportView(
                library: customLevelLibrary,
                initialCode: incomingSharedCode,
                initialFileData: incomingLevelFileData
            ) { saved in
                incomingSharedCode = ""
                incomingLevelFileData = nil
                launch(.saved(saved))
            }
        }
    }

    private func handleOpenURL(_ url: URL) {
        if url.isFileURL && url.pathExtension.lowercased() == "pnm" {
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess { url.stopAccessingSecurityScopedResource() }
            }
            // Read before the security scope ends. Oversized files are
            // rejected by the importer instead of being fully loaded.
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if size > LevelFileCodec.maxFileBytes {
                incomingLevelFileData = Data(repeating: 0, count: LevelFileCodec.maxFileBytes + 1)
            } else {
                incomingLevelFileData = (try? Data(contentsOf: url)) ?? Data()
            }
            incomingSharedCode = ""
            activeGame = nil
            present(.importLevel)
            return
        }
        guard let code = LevelDeepLink.code(from: url.absoluteString) else { return }
        incomingLevelFileData = nil
        incomingSharedCode = code
        activeGame = nil
        present(.importLevel)
    }
}

private struct HomeView: View {
    let progress: LevelProgress
    let savedLevelCount: Int
    let onContinue: () -> Void
    let continueLevelID: Int
    let onOpen: (AppRootView.Sheet) -> Void
    let onTutorial: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            ScrollView {
                Group {
                    if wide {
                        HStack(alignment: .center, spacing: 28) {
                            VStack(spacing: 18) {
                                header
                                playButton
                            }
                            .frame(maxWidth: .infinity)
                            VStack(spacing: 14) {
                                tiles
                                settingsButton
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .frame(minHeight: proxy.size.height - 40)
                    } else {
                        VStack(spacing: 22) {
                            header.padding(.top, 36)
                            playButton
                            tiles
                            settingsButton
                        }
                        .frame(maxWidth: 560)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("Push N' Move")
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(.white)
            Text("Pull blocks out of the wall. Climb to the flag.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
            Text("\(progress.completedCount) of \(LevelCatalog.levels.count) levels cleared")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PushNMovePalette.accent)
                .padding(.top, 4)
        }
    }

    private var playButton: some View {
        Button(action: onContinue) {
            HStack {
                Image(systemName: "play.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Play")
                        .font(.title2.weight(.bold))
                    Text("Level \(LevelCatalog.displayNumber(for: continueLevelID)): \(LevelCatalog.title(for: continueLevelID))")
                        .font(.subheadline)
                        .opacity(0.85)
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(.black)
            .padding(18)
            .background(PushNMovePalette.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Starts the first level you have not cleared")
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            HomeTile(title: "All Levels", subtitle: "\(LevelCatalog.levels.count) puzzles", systemImage: "square.grid.3x3.fill", tint: .blue) {
                onOpen(.levels)
            }
            HomeTile(title: "Create", subtitle: "Image, text, or editor", systemImage: "wand.and.stars", tint: .purple) {
                onOpen(.create)
            }
            HomeTile(title: "My Levels", subtitle: savedLevelCount == 1 ? "1 saved" : "\(savedLevelCount) saved", systemImage: "square.stack.fill", tint: .orange) {
                onOpen(.myLevels)
            }
            HomeTile(title: "Tutorial", subtitle: "Learn the moves", systemImage: "graduationcap.fill", tint: PushNMovePalette.warmGold) {
                onTutorial()
            }
        }
    }

    private var settingsButton: some View {
        Button {
            onOpen(.settings)
        } label: {
            Label("Settings", systemImage: "gearshape.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(PNMGameButtonStyle())
    }
}

private struct HomeTile: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .padding(16)
            .background(PushNMovePalette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(tint.opacity(0.45), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

/// Lets the player pick how to create a level.
private struct CreateMenuView: View {
    let onChoose: (AppRootView.Sheet) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    option("From a Photo", "Turn a picture into pixel art, then make it playable.", "photo.on.rectangle.angled", .imageGenerator)
                    if PushNMovePlatform.isRunningOnMac {
                        option("From Text", "Describe a subject and get an editable puzzle.", "text.bubble.fill", .textGenerator)
                    }
                    option("Level Editor", "Paint blocks by hand.", "square.and.pencil", .editor)
                }
                .listRowBackground(PushNMovePalette.card)
            }
            .scrollContentBackground(.hidden)
            .background(PushNMovePalette.background)
            .navigationTitle("Create")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func option(_ title: String, _ detail: String, _ symbol: String, _ target: AppRootView.Sheet) -> some View {
        Button {
            onChoose(target)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title2)
                    .frame(width: 36)
                    .foregroundStyle(PushNMovePalette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.white)
                    Text(detail).font(.caption).foregroundStyle(.white.opacity(0.72))
                }
            }
            .padding(.vertical, 6)
        }
    }
}
