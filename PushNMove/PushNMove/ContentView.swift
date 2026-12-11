//
//  ContentView.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//

import SwiftUI
import RealityKit
import UIKit

/// The gameplay screen. AppRootView opens it with a GameLaunch and
/// closes it through `onExit`.
struct ContentView: View {

    let launch: GameLaunch
    let levelProgress: LevelProgress
    let customLevelLibrary: CustomLevelLibrary
    @Bindable var controlPreferences: ControlPreferences
    let onExit: () -> Void
    let onEditDraft: (LevelEditorDraft) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var gameState: GameState
    @State private var selectedLevelID: Int
    @State private var customLevelTitle: String
    @State private var currentDraft: LevelEditorDraft?
    @State private var savedLevel: SavedCustomLevel?
    @State private var tutorialProgress = TutorialProgress()
    @State private var isTutorialActive: Bool
    @State private var tutorialJustFinished = false
    @State private var showingLevelPicker = false
    @State private var showingDebugHUD = false
    @State private var showingHintPanel = false
    @State private var showingControlSettings = false
    @State private var boardSceneRevision = 0
    @State private var characterPreparationToken = 0
    @State private var cameraMode: GameCameraMode = .front
    @State private var characterPose: CharacterPose = .idle
    @State private var characterMotionToken = 0
    @State private var visualPlayerState: PlayerState?
    @State private var activeFall: CharacterMotion.FallTransition?
    @State private var activeManholeTraversal: ManholeTraversal?
    @State private var activePulloutSwitchActivation: PulloutSwitchActivation?
    @State private var activeResetSwitchActivation: ResetSwitchActivation?
    @State private var rewindController = RewindPresentationController()
    @State private var rewindTask: Task<Void, Never>?
    @State private var isHoldingRewind = false
    @State private var blockSparkleContact: BlockSparkleContact?
    @State private var characterLandingOffset = SIMD3<Float>.zero
    @State private var currentDirectionalInput = DirectionalInput.zero
    @State private var airborneTask: Task<Void, Never>?
    @State private var keyboardMovementTask: Task<Void, Never>?
    @State private var keyboardMovementToken = UUID()
    @State private var keyboardRewindTask: Task<Void, Never>?
    @State private var keyboardInputState = KeyboardInputState()
    @State private var keyboardRewindDidBeginHold = false
    @State private var showingPauseOverlay = false
    @FocusState private var gameplayKeyboardFocused: Bool
    @AppStorage("PushNMove.cameraTrackingMode.v1")
    private var cameraTrackingModeRaw = CameraTrackingMode.fixed.rawValue

    init(
        launch: GameLaunch,
        levelProgress: LevelProgress,
        customLevelLibrary: CustomLevelLibrary,
        controlPreferences: ControlPreferences,
        onExit: @escaping () -> Void,
        onEditDraft: @escaping (LevelEditorDraft) -> Void
    ) {
        self.launch = launch
        self.levelProgress = levelProgress
        self.customLevelLibrary = customLevelLibrary
        self.controlPreferences = controlPreferences
        self.onExit = onExit
        self.onEditDraft = onEditDraft

        var levelID = 0
        var title = "Custom Level"
        var draft: LevelEditorDraft?
        var saved: SavedCustomLevel?
        var tutorial = false
        let game: GameState
        switch launch.kind {
        case .builtIn(let id):
            levelID = id
            game = LevelCatalog.makeGame(for: id)
        case .tutorial:
            levelID = TutorialCatalog.steps.first?.levelID ?? 1
            tutorial = true
            game = LevelCatalog.makeGame(for: levelID)
        case .saved(let level):
            title = level.name
            saved = level
            game = level.makeGame()
        case .draft(let level):
            title = "Playtest"
            draft = level
            game = level.makeGame()
        }
        _gameState = State(initialValue: game)
        _selectedLevelID = State(initialValue: levelID)
        _customLevelTitle = State(initialValue: title)
        _currentDraft = State(initialValue: draft)
        _savedLevel = State(initialValue: saved)
        _isTutorialActive = State(initialValue: tutorial)
    }

    private var selectedControlMode: GameControlMode {
        controlPreferences.controlMode
    }

    private var cameraTrackingMode: CameraTrackingMode {
        CameraTrackingMode(rawValue: cameraTrackingModeRaw) ?? .fixed
    }

    private var usingInvisibleControls: Bool { selectedControlMode == .invisible }
    private var usingClassicButtons: Bool { selectedControlMode == .buttons }
    private var usingVisibleJoystick: Bool { selectedControlMode == .joystick }
    private var showsTutorialHUD: Bool { isTutorialActive && tutorialProgress.currentStep != nil }

    private var levelTitle: String {
        if isTutorialActive || tutorialJustFinished { return "Tutorial" }
        return selectedLevelID == 0
            ? customLevelTitle
            : "Level \(LevelCatalog.displayNumber(for: selectedLevelID)): \(LevelCatalog.title(for: selectedLevelID))"
    }

    private var canReceiveTouchInput: Bool {
        scenePhase == .active
            && !showingLevelPicker && !showingHintPanel && !showingControlSettings
            && !gameState.isComplete && activeFall == nil
            && activeManholeTraversal == nil
            && activePulloutSwitchActivation == nil
            && activeResetSwitchActivation == nil
            && !rewindController.isRewinding
    }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            RealityView { content in
                content.camera = .virtual

                let board = BoardRenderer.makeBoard(
                    from: gameState.level
                )

                // Prefer the Quaternius USDZ character; fall back to
                // an original, code-generated humanoid until it is bundled.
                board.addChild(
                    CharacterActor.make(
                        for: gameState.player,
                        in: gameState.level
                    )
                )

                // Outlines the block face currently in reach.
                board.addChild(TargetOutline.make())


                // The goal symbol belongs to its block's front face.
                // Its pennant rises from the block when pulled outward.
                if let goal = gameState.goal {
                    board.addChild(
                        GoalFlag.make(for: goal, in: gameState.level)
                    )
                }

                content.add(board)

                let camera = PerspectiveCamera()
                camera.name = GameCamera.name
                GameCamera.configureInitial(camera, in: gameState.level)
                content.add(camera)

            } update: { content in
                let level = gameState.level
                let playerState = rewindController.visualPlayerState
                    ?? visualPlayerState ?? gameState.player
                let target = gameState.targetBlock

                guard let board = content.entities.first(
                    where: { $0.name == "BoardRoot" }
                ) else {
                    return
                }

                if let camera = content.entities.first(
                    where: { $0.name == GameCamera.name }
                ) as? PerspectiveCamera {
                    GameCamera.apply(
                        cameraMode,
                        tracking: cameraTrackingMode,
                        renderedPlayerPosition: BoardRenderer.playerPosition(
                            for: playerState,
                            in: level
                        ) + characterLandingOffset + [
                            0,
                            rewindController.verticalOffset
                                + gameState.airborneVerticalOffset
                                    * BoardRenderer.blockSize,
                            0
                        ],
                        to: camera,
                        in: level
                    )
                }

               
                // Synchronize the connected visual shapes with the grid.
                GroupRenderer.sync(
                    in: board,
                    from: level,
                    contact: blockSparkleContact
                )
                ManholeRenderer.sync(in: board, from: level)
                PulloutSwitchRenderer.sync(
                    in: board,
                    from: level,
                    activeID: activePulloutSwitchActivation?.pulloutSwitch.id
                        ?? rewindPulloutSwitchID
                )
                ResetSwitchRenderer.sync(
                    in: board,
                    from: level,
                    activeID: activeResetSwitchActivation?.resetSwitch.id
                        ?? rewindResetSwitchID
                )
                PuzzleIdentifierRenderer.sync(
                    in: board,
                    from: level,
                    enabled: controlPreferences.nonColorIdentifiers
                )


                if let actor = board.findEntity(
                    named: CharacterActor.rootName
                ) {
                    CharacterActor.update(
                        actor,
                        for: playerState,
                        in: level,
                        // Lean against the block face whenever one is in
                        // reach, grabbing or not, so the gap never changes.
                        contact: activeFall == nil
                            && characterLandingOffset == .zero
                            && visualPlayerState == nil
                            && !rewindController.isRewinding
                            && !gameState.isAirborne
                            ? gameState.targetContact : nil,
                        followsLiveSimulation: !rewindController.isRewinding
                            && visualPlayerState == nil
                            && (gameState.isAirborne || currentDirectionalInput.isActive),
                        visualOffset: characterLandingOffset + [
                            0,
                            rewindController.verticalOffset
                                + gameState.airborneVerticalOffset
                                    * BoardRenderer.blockSize,
                            0
                        ],
                        pose: rewindController.isRewinding
                            ? rewindController.pose : characterPose
                    )
                }

                if let goal = gameState.goal,
                   let goalFlag = board.findEntity(
                    named: GoalFlag.rootName
                   ) {
                    GoalFlag.sync(
                        goalFlag,
                        for: goal,
                        in: level
                    )
                    GoalFlag.setCompleted(
                        gameState.isComplete,
                        on: goalFlag
                    )
                }

                
                // Rainbow-outline the whole piece the player would grab.
                TargetOutline.sync(
                    board: board,
                    target: target,
                    facing: playerState.facing,
                    in: level
                )

            }
            // A different level needs a fresh RealityKit scene.
            .id(boardSceneRevision)
            .ignoresSafeArea()
            .accessibilityHidden(true)

            if usingInvisibleControls {
                InvisibleTouchSurface(
                    enabled: canReceiveTouchInput,
                    handedness: controlPreferences.handedness,
                    sensitivity: controlPreferences.analogSensitivity,
                    deadZone: controlPreferences.analogDeadZone,
                    grabBehavior: controlPreferences.grabBehavior,
                    onAction: { performAction($0) },
                    onDirectionalInput: handleDirectionalInput,
                    isGrabbing: { gameState.isGrabbing }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(boardSceneRevision)
                .ignoresSafeArea()
                .accessibilityRepresentation {
                    VStack {
                        Button("Move toward wall") { performAction(.move(.up)) }
                        Button("Move away from wall") { performAction(.move(.down)) }
                        Button("Move left") { performAction(.move(.left)) }
                        Button("Move right") { performAction(.move(.right)) }
                        Button("Jump") { performAction(.jump) }
                        Button(gameState.isGrabbing ? "Release block" : "Grab block") {
                            performAction(gameState.isGrabbing ? .releaseGrab : .grab)
                        }
                        .disabled(!gameState.isGrabbing && !gameState.canGrab)
                    }
                }

                if controlPreferences.showInvisibleGuides {
                    InvisibleTouchGuide(
                        handedness: controlPreferences.handedness,
                        opacity: controlPreferences.controlOpacity
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .ignoresSafeArea()
                }
            }

            if usingInvisibleControls && !showsTutorialHUD {
                VStack {
                    Spacer()
                    Text(macKeyboardActive
                         ? keyboardControlGuide
                         : "Left side: drag to move  ·  Right side: tap to jump, hold to grab")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(.bottom, 10)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }

            if usingVisibleJoystick || usingClassicButtons {
                bottomControls
                    .allowsHitTesting(canReceiveTouchInput)
                    .id(boardSceneRevision)
            }

            // Compact tutorial bar in place of the bottom control guide.
            // The puzzle and character stay fully visible above it.
            if showsTutorialHUD, let step = tutorialProgress.currentStep {
                VStack {
                    Spacer()
                    TutorialHUD(
                        step: step,
                        stepNumber: tutorialProgress.stepIndex + 1,
                        stepCount: TutorialCatalog.steps.count,
                        controlMode: selectedControlMode,
                        handedness: controlPreferences.handedness,
                        keyboardEnabled: macKeyboardActive,
                        keyboardBindings: controlPreferences.keyboardBindings,
                        onRestart: { startTutorial() },
                        onSkip: {
                            tutorialProgress.skip()
                            isTutorialActive = false
                            onExit()
                        }
                    )
                    .frame(maxWidth: usingInvisibleControls ? 560 : 440)
                    .padding(.bottom, 8)
                }
                .padding(.horizontal, 16)
            }

            VStack(spacing: 10) {
                topBar
#if DEBUG
                if showingDebugHUD { debugPanel }
#endif
                if tutorialJustFinished {
                    finishedTutorialBanner
                } else if gameState.isComplete {
                    completionBanner
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            if showingPauseOverlay {
                pauseOverlay
            }
        }
        .sheet(isPresented: $showingLevelPicker) {
            LevelListView(progress: levelProgress) { id in loadLevel(id) }
        }
        .sheet(isPresented: $showingHintPanel) {
            GameplayHintPanel(snapshot: CurrentGameplaySnapshot.capture(from: gameState))
        }
        .sheet(isPresented: $showingControlSettings, onDismiss: cancelActiveControlInput) {
            ControlsAccessibilitySettingsView(preferences: controlPreferences)
        }
        .task(id: characterMotionToken) {
            let token = characterMotionToken
            if let traversal = activeManholeTraversal {
                visualPlayerState = traversal.start
                characterPose = .enterManhole
                characterLandingOffset = [0, -BoardRenderer.blockSize * 0.55, 0]
                try? await Task.sleep(for: .milliseconds(260))
                guard !Task.isCancelled && characterMotionToken == token else { return }
                visualPlayerState = traversal.end
                characterPose = .emergeManhole
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled && characterMotionToken == token else { return }
                characterLandingOffset = .zero
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled && characterMotionToken == token else { return }
                activeManholeTraversal = nil
                visualPlayerState = nil
                characterPose = CharacterMotion.restingPose(
                    isGrabbing: gameState.isGrabbing,
                    isComplete: gameState.isComplete
                )
                return
            }
            if let fall = activeFall {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled && characterMotionToken == token else {
                    return
                }

                characterPose = .fall
                visualPlayerState = fall.landing
                let ledgePosition = BoardRenderer.playerPosition(
                    for: fall.ledge,
                    in: gameState.level
                )
                let landingPosition = BoardRenderer.playerPosition(
                    for: fall.landing,
                    in: gameState.level
                )
                let fallDuration = CharacterActor.movementDuration(
                    for: .fall,
                    distance: simd_distance(ledgePosition, landingPosition)
                )
                try? await Task.sleep(for: .seconds(fallDuration))
                guard !Task.isCancelled && characterMotionToken == token else {
                    return
                }

                activeFall = nil
                visualPlayerState = nil
                characterPose = .land
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled && characterMotionToken == token else {
                    return
                }
                characterPose = CharacterMotion.restingPose(
                    isGrabbing: gameState.isGrabbing,
                    isComplete: gameState.isComplete
                )
                return
            }

            // Keep the Walk animation active between held steps.
            // Other one-shot poses retain the previous 320 ms reset.
            let resetDelay: Int64 = characterPose == .walk ? 480 : 320
            try? await Task.sleep(for: .milliseconds(resetDelay))
            guard !Task.isCancelled && characterMotionToken == token else {
                return
            }
            characterPose = CharacterMotion.restingPose(
                isGrabbing: gameState.isGrabbing,
                isComplete: gameState.isComplete
            )
        }
        .task(id: characterPreparationToken) {
            let preparationToken = characterPreparationToken
            guard scenePhase == .active,
                  CharacterActor.renderMode == .idleSkeleton else { return }
            let prepared = await CharacterActor.prepareIdleModel()
            guard !Task.isCancelled,
                  preparationToken == characterPreparationToken,
                  prepared,
                  CharacterActor.renderMode == .idleSkeleton,
                  scenePhase == .active else { return }
            // Rebuild the RealityKit scene after the asynchronous load so the
            // cached idle prototype replaces the temporary fallback.
            boardSceneRevision += 1
        }
        .onChange(of: gameState.isComplete) { _, completed in
            if completed {
                HapticFeedbackRouter.play(
                    .success,
                    enabled: controlPreferences.hapticsEnabled
                )
                if selectedLevelID > 0 && !isTutorialActive {
                    levelProgress.recordCompletion(
                        levelID: selectedLevelID,
                        moves: gameState.moveCount
                    )
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                characterPreparationToken += 1
                cancelRewindPresentation()
                cancelKeyboardInput()
            } else if PushNMovePlatform.isRunningOnMac {
                characterPreparationToken += 1
            }
        }
        .onChange(of: controlPreferences.controlMode) { _, _ in
            cancelActiveControlInput()
        }
        .onChange(of: controlPreferences.handedness) { _, _ in
            cancelActiveControlInput()
        }
        .onChange(of: controlPreferences.analogSensitivity) { _, _ in
            cancelActiveControlInput()
        }
        .onChange(of: controlPreferences.analogDeadZone) { _, _ in
            cancelActiveControlInput()
        }
        .onChange(of: controlPreferences.grabBehavior) { _, _ in
            cancelActiveControlInput()
        }
        .onDisappear {
            cancelRewindPresentation()
            cancelKeyboardInput()
        }
        .onAppear {
            updateMusic()
            if PushNMovePlatform.isRunningOnMac && controlPreferences.keyboardEnabled {
                gameplayKeyboardFocused = true
            }
        }
        .onChange(of: isShowingMenu) { _, _ in updateMusic() }
        .onChange(of: controlPreferences.keyboardEnabled) { _, enabled in
            if enabled && PushNMovePlatform.isRunningOnMac {
                gameplayKeyboardFocused = true
            } else {
                cancelKeyboardInput()
                gameplayKeyboardFocused = false
            }
        }
        .onChange(of: gameplayKeyboardFocused) { _, focused in
            if !focused { cancelKeyboardInput() }
        }
        .focusable(PushNMovePlatform.isRunningOnMac && controlPreferences.keyboardEnabled)
        .focused($gameplayKeyboardFocused)
        .onKeyPress(phases: .all, action: handleKeyboardPress)
    }

    /// Full menus opened over the game switch to the menu music;
    /// closing them resumes the level music where it left off.
    private var isShowingMenu: Bool {
        showingLevelPicker || showingControlSettings || showingPauseOverlay
    }

    private var macKeyboardActive: Bool {
        PushNMovePlatform.isRunningOnMac && controlPreferences.keyboardEnabled
    }

    private var keyboardControlGuide: String {
        KeyboardHUDFormatter.guide(
            bindings: controlPreferences.keyboardBindings,
            grabBehavior: controlPreferences.grabBehavior
        )
    }

    private func updateMusic() {
        MusicPlayer.shared.play(isShowingMenu ? .menu : .level)
    }

    private var pauseOverlay: some View {
        VStack(spacing: 14) {
            Text("Paused")
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
            Button("Resume") {
                showingPauseOverlay = false
                gameplayKeyboardFocused = true
            }
            .buttonStyle(PNMGameButtonStyle())
            Button("Restart Level") {
                showingPauseOverlay = false
                restartCurrentLevel()
                gameplayKeyboardFocused = true
            }
            .buttonStyle(PNMGameButtonStyle())
            Button("Home") {
                showingPauseOverlay = false
                cancelActiveControlInput()
                onExit()
            }
            .buttonStyle(PNMGameButtonStyle())
        }
        .padding(28)
        .frame(maxWidth: 280)
        .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pause menu")
    }

    // MARK: - HUD

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                cancelActiveControlInput()
                onExit()
            } label: {
                Image(systemName: "house.fill")
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(PNMGameButtonStyle())
            .accessibilityLabel("Home")

            VStack(spacing: 2) {
                Text(levelTitle)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 10) {
                    Text("Moves: \(gameState.moveCount)")
                    if selectedLevelID > 0, let best = levelProgress.bestMoves(for: selectedLevelID) {
                        Text("Best: \(best)")
                    }
                }
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(PushNMovePalette.accent)
                Text(gameState.statusText)
                    .font(.caption2)
                    .foregroundStyle(gameState.isGrabbing ? .mint : .white.opacity(0.75))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityElement(children: .combine)

            RewindPressControl(
                enabled: gameState.canUndo,
                onTap: requestSingleRewind,
                onHoldStart: startContinuousRewind,
                onHoldEnd: stopContinuousRewind
            ) {
                Image(systemName: "backward.fill")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 22, height: 22)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .opacity(gameState.canUndo ? 1 : 0.45)
            }
            .accessibilityLabel("Rewind")
            .accessibilityHint("Tap to undo one action. Hold to keep rewinding.")

            gameMenu
        }
    }

    private var gameMenu: some View {
        Menu {
            Button {
                showingHintPanel = true
            } label: {
                Label("Hint", systemImage: "lightbulb")
            }
            Button {
                restartCurrentLevel()
            } label: {
                Label("Restart Level", systemImage: "arrow.counterclockwise")
            }
            if let currentDraft {
                Button {
                    cancelActiveControlInput()
                    onEditDraft(currentDraft)
                } label: {
                    Label("Edit Level", systemImage: "square.and.pencil")
                }
            }
            if !isTutorialActive {
                Button {
                    showingLevelPicker = true
                } label: {
                    Label("Choose Level", systemImage: "square.grid.3x3")
                }
            }
            Picker("Camera Angle", selection: $cameraMode) {
                ForEach(GameCameraMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            Button {
                cancelActiveControlInput()
                showingControlSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
#if DEBUG
            Divider()
            Button {
                showingDebugHUD.toggle()
            } label: {
                Label(showingDebugHUD ? "Hide Debug Info" : "Show Debug Info", systemImage: "ladybug")
            }
            if showingDebugHUD {
                // Device diagnostic: switch how the character is
                // drawn to isolate rendering artifacts.
                Picker(
                    "Character Rendering",
                    selection: Binding(
                        get: { CharacterActor.renderMode },
                        set: { mode in
                            CharacterActor.renderMode = mode
                            characterPreparationToken += 1
                            boardSceneRevision += 1
                        }
                    )
                ) {
                    ForEach(CharacterActor.RenderMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }
#endif
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.subheadline.weight(.bold))
                .frame(width: 22, height: 22)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(PushNMovePalette.cardRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityLabel("Game menu")
    }

    private var debugPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            if selectedLevelID > 0 {
                Text(LevelCatalog.objective(for: selectedLevelID))
            }
            Text("Depth \(gameState.player.depth) | Height \(gameState.player.elevation) | History \(gameState.historyCount)")
            Text(
                gameState.targetPullDepth.map {
                    "Target: \(gameState.targetGroupCount) blocks | Depth: \($0) / 3"
                } ?? "No block in reach"
            )
            HStack(spacing: 8) {
                Button("Push (debug)") { performAction(.push) }
                    .disabled(!gameState.canPush)
                Button("Pull (debug)") { performAction(.pull) }
                    .disabled(!gameState.canPull)
            }
            .buttonStyle(.bordered)
        }
        .font(.caption)
        .foregroundStyle(.white)
        .padding(10)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
    }

    private var completionBanner: some View {
        VStack(spacing: 10) {
            Text("Level Complete!")
                .font(.title2.weight(.heavy))
                .foregroundStyle(.green)
            Text("\(gameState.moveCount) moves")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            HStack(spacing: 12) {
                if isTutorialActive {
                    Button("Retry Level") { restartCurrentLevel() }
                        .buttonStyle(PNMGameButtonStyle())
                } else if selectedLevelID > 0, let next = LevelCatalog.nextID(after: selectedLevelID) {
                    Button("Next Level") { loadLevel(next) }
                        .buttonStyle(PNMGameButtonStyle(tint: PushNMovePalette.accent, foreground: .black))
                } else if let currentDraft {
                    Button("Edit Level") { onEditDraft(currentDraft) }
                        .buttonStyle(PNMGameButtonStyle(tint: PushNMovePalette.accent, foreground: .black))
                }
                if !isTutorialActive {
                    Button("Play Again") { restartCurrentLevel() }
                        .buttonStyle(PNMGameButtonStyle())
                }
                Button("Home") { onExit() }
                    .buttonStyle(PNMGameButtonStyle())
            }
        }
        .padding(18)
        .background(.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var finishedTutorialBanner: some View {
        VStack(spacing: 10) {
            Text("Tutorial Complete!")
                .font(.title2.weight(.heavy))
                .foregroundStyle(PushNMovePalette.warmGold)
            Text("You know every move. Try the levels next.")
                .font(.subheadline)
                .foregroundStyle(.white)
            HStack(spacing: 12) {
                Button("Play Level 1") {
                    tutorialJustFinished = false
                    loadLevel(LevelCatalog.levels.first?.id ?? 1)
                }
                .buttonStyle(PNMGameButtonStyle(tint: PushNMovePalette.accent, foreground: .black))
                Button("Home") { onExit() }
                    .buttonStyle(PNMGameButtonStyle())
            }
        }
        .padding(18)
        .background(.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// Joystick or arrow buttons on one side, Jump and Grab on the other.
    private var bottomControls: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 18) {
                if controlPreferences.handedness == .right {
                    movementControl
                    Spacer(minLength: 12)
                    actionButtons
                } else {
                    actionButtons
                    Spacer(minLength: 12)
                    movementControl
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .opacity(controlPreferences.controlOpacity)
        }
    }

    @ViewBuilder
    private var movementControl: some View {
        if usingVisibleJoystick {
            VisibleJoystickSurface(
                enabled: canReceiveTouchInput,
                sensitivity: controlPreferences.analogSensitivity,
                deadZone: controlPreferences.analogDeadZone,
                reducedMotion: controlPreferences.effectiveReducedMotion(
                    systemReduceMotion: systemReduceMotion
                ),
                onMove: handleDirectionalInput
            )
            .frame(
                width: VisibleJoystickRules.size * controlPreferences.controlScale,
                height: VisibleJoystickRules.size * controlPreferences.controlScale
            )
            .accessibilityLabel("Movement joystick")
        } else {
            VStack(spacing: 6) {
                moveButton(.up, symbol: "arrow.up", label: "Move toward wall")
                HStack(spacing: 6) {
                    moveButton(.left, symbol: "arrow.left", label: "Move left")
                    moveButton(.down, symbol: "arrow.down", label: "Move away from wall")
                    moveButton(.right, symbol: "arrow.right", label: "Move right")
                }
            }
            .scaleEffect(controlPreferences.controlScale)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                performAction(.jump)
            } label: {
                Label("Jump", systemImage: "arrow.up.circle.fill")
                    .frame(width: 96, height: 30)
            }
            .buttonStyle(PNMGameButtonStyle(tint: .cyan, foreground: .black))
            .accessibilityLabel("Jump")

            Button {
                performAction(gameState.isGrabbing ? .releaseGrab : .grab)
            } label: {
                Label(
                    gameState.isGrabbing ? "Release" : "Grab",
                    systemImage: gameState.isGrabbing ? "hand.raised.fill" : "hand.point.up.fill"
                )
                .frame(width: 96, height: 30)
            }
            .buttonStyle(PNMGameButtonStyle(tint: gameState.isGrabbing ? .mint : .blue, foreground: gameState.isGrabbing ? .black : .white))
            .disabled(!gameState.isGrabbing && !gameState.canGrab)
            .opacity(!gameState.isGrabbing && !gameState.canGrab ? 0.5 : 1)
            .accessibilityLabel(gameState.isGrabbing ? "Release block" : "Grab block")
        }
        .scaleEffect(controlPreferences.controlScale, anchor: .bottom)
    }

    // MARK: - Level loading

    /// Loading a level also gives it fresh Undo history.
    private func loadLevel(_ id: Int, keepTutorial: Bool = false) {
        // Choosing any level outside the tutorial flow ends the tutorial,
        // so beginner prompts never follow the player into other levels.
        if !keepTutorial { isTutorialActive = false }
        selectedLevelID = id
        currentDraft = nil
        savedLevel = nil
        resetPresentation(with: LevelCatalog.makeGame(for: id))
    }

    private func restartCurrentLevel() {
        if selectedLevelID > 0 {
            loadLevel(selectedLevelID, keepTutorial: isTutorialActive)
        } else if let currentDraft {
            resetPresentation(with: currentDraft.makeGame())
        } else if let savedLevel {
            resetPresentation(with: savedLevel.makeGame())
        } else {
            performAction(.reset)
        }
    }

    private func resetPresentation(with game: GameState) {
        cancelRewindPresentation()
        characterPreparationToken += 1
        gameState = game
        cameraMode = .front
        characterPose = .idle
        visualPlayerState = nil
        activeFall = nil
        activeManholeTraversal = nil
        activePulloutSwitchActivation = nil
        activeResetSwitchActivation = nil
        characterLandingOffset = .zero
        characterMotionToken += 1
        boardSceneRevision += 1
    }

    // MARK: - Tutorial

    private func startTutorial() {
        tutorialProgress.restart()
        tutorialJustFinished = false
        isTutorialActive = true
        loadLevel(TutorialCatalog.steps.first?.levelID ?? 1, keepTutorial: true)
    }

    private func consumeTutorialEvent(_ event: TutorialEvent) {
        guard isTutorialActive else { return }
        guard tutorialProgress.consume(event) else { return }
        HapticFeedbackRouter.play(.success, enabled: controlPreferences.hapticsEnabled)
        if tutorialProgress.isFinished {
            isTutorialActive = false
            tutorialJustFinished = true
            return
        }
        // Each lesson has its own level; move there after a short pause
        // so the player sees the result of the step they just finished.
        if let next = tutorialProgress.currentStep, next.levelID != selectedLevelID {
            let expectedStep = next.id
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                guard isTutorialActive, tutorialProgress.currentStep?.id == expectedStep else { return }
                loadLevel(next.levelID, keepTutorial: true)
            }
        }
    }

    /// Reports a successful push or pull, including whether it moved a
    /// connected group and whether it was made from the side of a block.
    private func reportTutorialExtension(groupSize: Int, facing: GridDirection) {
        guard isTutorialActive else { return }
        consumeTutorialEvent(.extended)
        if groupSize > 1 { consumeTutorialEvent(.connectedGroup) }
        if facing == .left || facing == .right { consumeTutorialEvent(.sideInteraction) }
    }

    /// Loading a level also gives it fresh Undo history.


    private func cancelActiveControlInput() {
        cancelKeyboardInput()
        gameState.endContinuousMovement(cancelled: true)
        currentDirectionalInput = .zero
        isHoldingRewind = false
        rewindTask?.cancel()
        rewindTask = nil
        if rewindController.isRewinding {
            rewindController.cancelAndReconcile(
                to: gameState.player,
                isGrabbing: gameState.isGrabbing
            )
            rewindController.clearVisualOverride()
        }
        if gameState.isGrabbing {
            gameState.handle(.releaseGrab)
            characterPose = .idle
            characterMotionToken += 1
        }
    }

    private func cancelKeyboardInput() {
        keyboardMovementToken = UUID()
        keyboardMovementTask?.cancel()
        keyboardMovementTask = nil
        keyboardRewindTask?.cancel()
        keyboardRewindTask = nil
        keyboardInputState.reset()
        keyboardRewindDidBeginHold = false
        gameState.endContinuousMovement(cancelled: true)
        currentDirectionalInput = .zero
        if gameState.isGrabbing {
            gameState.handle(.releaseGrab)
        }
    }

    private func handleKeyboardPress(_ press: KeyPress) -> KeyPress.Result {
        guard PushNMovePlatform.isRunningOnMac,
              scenePhase == .active,
              gameplayKeyboardFocused,
              controlPreferences.keyboardEnabled,
              !showingLevelPicker,
              !showingControlSettings,
              !showingPauseOverlay,
              press.modifiers.contains(.command) == false,
              press.modifiers.contains(.control) == false,
              press.modifiers.contains(.option) == false,
              let action = keyboardAction(for: press) else {
            return .ignored
        }

        switch press.phase {
        case .down:
            guard keyboardInputState.press(action) else { return .handled }
            handleKeyboardDown(action)
        case .repeat:
            // Movement is driven by our task, not operating-system key repeat.
            break
        case .up:
            keyboardInputState.release(action)
            handleKeyboardUp(action)
        default:
            break
        }
        return .handled
    }

    private func keyboardAction(for press: KeyPress) -> KeyboardGameplayAction? {
        let characters = press.characters.lowercased()
        return KeyboardGameplayAction.allCases.first { action in
            preferencesForKeyboard.keyboardBinding(for: action).keys.contains { key in
                key.eventCharacters == characters
            }
        }
    }

    private var preferencesForKeyboard: ControlPreferences { controlPreferences }

    private func handleKeyboardDown(_ action: KeyboardGameplayAction) {
        switch action {
        case .moveForward, .moveBackward, .moveLeft, .moveRight:
            beginKeyboardMovement()
        case .jump:
            performAction(.jump)
        case .grab:
            if controlPreferences.grabBehavior == .toggle {
                performAction(gameState.isGrabbing ? .releaseGrab : .grab)
            } else if !gameState.isGrabbing {
                performAction(.grab)
            }
        case .rewind:
            beginKeyboardRewind()
        case .pause:
            showingPauseOverlay = true
            cancelActiveControlInput()
            gameplayKeyboardFocused = true
        }
    }

    private func handleKeyboardUp(_ action: KeyboardGameplayAction) {
        switch action {
        case .moveForward, .moveBackward, .moveLeft, .moveRight:
            if keyboardDirectionInput.isActive {
                currentDirectionalInput = keyboardDirectionInput
            } else {
                keyboardMovementTask?.cancel()
                keyboardMovementTask = nil
                handleDirectionalInput(.zero, phase: .ended, deltaTime: 0)
            }
        case .grab:
            if controlPreferences.grabBehavior == .hold && gameState.isGrabbing {
                performAction(.releaseGrab)
            }
        case .rewind:
            finishKeyboardRewind()
        case .jump, .pause:
            break
        }
    }

    private var keyboardDirectionInput: DirectionalInput {
        keyboardInputState.directionalInput
    }

    private func beginKeyboardMovement() {
        currentDirectionalInput = keyboardDirectionInput
        guard keyboardMovementTask == nil, currentDirectionalInput.isActive else { return }
        guard canReceiveTouchInput else { return }
        let token = UUID()
        keyboardMovementToken = token
        handleDirectionalInput(currentDirectionalInput, phase: .began, deltaTime: 0.05)
        keyboardMovementTask = Task { @MainActor in
            while !Task.isCancelled && keyboardMovementToken == token {
                let input = keyboardDirectionInput
                guard input.isActive, canReceiveTouchInput else { break }
                currentDirectionalInput = input
                handleDirectionalInput(input, phase: .changed, deltaTime: 0.05)
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard keyboardMovementToken == token else { return }
            if !Task.isCancelled {
                handleDirectionalInput(.zero, phase: .ended, deltaTime: 0)
            }
            keyboardMovementTask = nil
        }
    }

    private func beginKeyboardRewind() {
        guard !keyboardRewindDidBeginHold else { return }
        keyboardRewindDidBeginHold = false
        keyboardRewindTask?.cancel()
        keyboardRewindTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(RewindPresentationController.holdThreshold))
            guard !Task.isCancelled, keyboardInputState.pressed.contains(.rewind) else { return }
            keyboardRewindDidBeginHold = true
            startContinuousRewind()
        }
    }

    private func finishKeyboardRewind() {
        keyboardRewindTask?.cancel()
        keyboardRewindTask = nil
        if keyboardRewindDidBeginHold {
            stopContinuousRewind()
        } else {
            requestSingleRewind()
        }
        keyboardRewindDidBeginHold = false
    }





    private func performAction(_ action: PlayerAction) {
        gameState.endContinuousMovement()
        if gameState.isAirborne {
            if case .reset = action {
                airborneTask?.cancel()
                airborneTask = nil
                gameState.cancelAirborneMovement(restoreLaunch: true)
            } else {
                return
            }
        }
        if case .jump = action,
           !usingClassicButtons,
           !gameState.hasContextualJumpTarget {
            startAirborneJump()
            return
        }
        if case .undo = action {
            requestSingleRewind()
            return
        }
        if case .reset = action, rewindController.isRewinding || isHoldingRewind {
            cancelRewindPresentation()
        }
        guard CharacterMotion.acceptsInput(during: activeFall),
              CharacterMotion.acceptsManholeInput(
                during: activeManholeTraversal
              ), CharacterMotion.acceptsPulloutSwitchInput(
                during: activePulloutSwitchActivation
              ), CharacterMotion.acceptsResetSwitchInput(
                during: activeResetSwitchActivation
              ), !rewindController.isRewinding else { return }

        let before = gameState.player
        let beforeLevel = gameState.level
        let heldBefore = gameState.isGrabbing
        let groupBefore = gameState.targetGroupCount
        characterLandingOffset = .zero
        let contactBefore = gameState.targetBlock.map { target in
            BlockSparkleContact(
                cell: GridCellPosition(x: target.x, y: target.y),
                facing: before.facing,
                playerDepth: before.depth
            )
        }

        gameState.handle(action)

        if isTutorialActive {
            switch action {
            case .move:
                if before.elevation < gameState.player.elevation { consumeTutorialEvent(.climbed) }
                if before != gameState.player { consumeTutorialEvent(.moved) }
            case .grab:
                if !heldBefore && gameState.isGrabbing { consumeTutorialEvent(.grabbed) }
            case .pull, .push:
                if beforeLevel != gameState.level {
                    reportTutorialExtension(groupSize: groupBefore, facing: before.facing)
                }
            case .undo:
                consumeTutorialEvent(.rewound)
            default:
                break
            }
            if gameState.lastManholeTraversal != nil { consumeTutorialEvent(.usedManhole) }
            if gameState.lastPulloutSwitchActivation != nil { consumeTutorialEvent(.usedPulloutSwitch) }
            if gameState.lastResetSwitchActivation != nil { consumeTutorialEvent(.usedResetSwitch) }
            if gameState.isComplete { consumeTutorialEvent(.completed) }
        }

        if let traversal = gameState.lastManholeTraversal {
            HapticFeedbackRouter.play(.mediumImpact, enabled: controlPreferences.hapticsEnabled)
            activeManholeTraversal = traversal
            visualPlayerState = traversal.start
            characterPose = .enterManhole
            characterMotionToken += 1
            return
        }

        if let activation = gameState.lastPulloutSwitchActivation {
            HapticFeedbackRouter.play(.rigidImpact, enabled: controlPreferences.hapticsEnabled)
            activePulloutSwitchActivation = activation
            visualPlayerState = activation.start
            characterPose = .idle
            characterMotionToken += 1
            let presentationToken = characterMotionToken
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                guard characterMotionToken == presentationToken else { return }
                visualPlayerState = nil
                activePulloutSwitchActivation = nil
                characterPose = .idle
            }
            return
        }

        if let activation = gameState.lastResetSwitchActivation {
            HapticFeedbackRouter.play(.success, enabled: controlPreferences.hapticsEnabled)
            activeResetSwitchActivation = activation
            visualPlayerState = activation.end
            characterPose = .land
            characterMotionToken += 1
            let presentationToken = characterMotionToken
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                guard characterMotionToken == presentationToken else { return }
                visualPlayerState = nil
                activeResetSwitchActivation = nil
                characterPose = .idle
            }
            return
        }

        if case .jump = action,
           gameState.statusText.localizedCaseInsensitiveContains("manhole") {
            HapticFeedbackRouter.play(.warning, enabled: controlPreferences.hapticsEnabled)
        }

        if case .grab = action, !heldBefore, gameState.isGrabbing {
            HapticFeedbackRouter.play(.lightImpact, enabled: controlPreferences.hapticsEnabled)
        } else if (action.isBlockManipulation && beforeLevel != gameState.level) {
            HapticFeedbackRouter.play(.rigidImpact, enabled: controlPreferences.hapticsEnabled)
        }

        if gameState.player.elevation < before.elevation,
           case .move(let direction) = action {
            characterLandingOffset = visualLandingOffset(for: direction)
        }

        // Only successful push/pull actions produce a contact burst.
        blockSparkleContact = BlockSparkleContact.shouldEmit(
            for: action,
            wasGrabbing: heldBefore,
            changedBlockDepth: beforeLevel != gameState.level
        ) ? contactBefore : nil

        let nextPose = CharacterMotion.pose(
            for: action,
            before: before,
            after: gameState.player,
            levelChanged: beforeLevel != gameState.level,
            wasGrabbing: heldBefore,
            isGrabbing: gameState.isGrabbing,
            isComplete: gameState.isComplete
        )
        if let fall = CharacterMotion.fallTransition(
            before: before,
            after: gameState.player
        ) {
            characterLandingOffset = .zero
            activeFall = fall
            visualPlayerState = fall.ledge
            characterPose = .walk
        } else {
            visualPlayerState = nil
            characterPose = nextPose
        }
        characterMotionToken += 1
    }



    private func handleDirectionalInput(
        _ input: DirectionalInput,
        phase: ContinuousInputPhase,
        deltaTime: TimeInterval
    ) {
        switch phase {
        case .began:
            guard canReceiveTouchInput else { return }
            currentDirectionalInput = input
            if gameState.isAirborne { return }
            gameState.beginContinuousMovement()

        case .changed:
            currentDirectionalInput = input
            if gameState.isAirborne { return }
            guard canReceiveTouchInput else {
                gameState.endContinuousMovement()
                return
            }
            let before = gameState.player
            let levelBefore = isTutorialActive ? gameState.level : nil
            let groupBefore = gameState.targetGroupCount
            gameState.updateContinuousMovement(input, deltaTime: deltaTime)
            // Continuous controls must report tutorial progress too;
            // otherwise the first lesson can only advance with buttons.
            if isTutorialActive {
                if gameState.player != before { consumeTutorialEvent(.moved) }
                if let levelBefore, levelBefore != gameState.level {
                    reportTutorialExtension(groupSize: groupBefore, facing: before.facing)
                }
            }
            if gameState.isAirborne {
                characterPose = .fall
                characterMotionToken += 1
                startAirborneSimulation()
                return
            }
            if let fall = CharacterMotion.fallTransition(
                before: before,
                after: gameState.player
            ) {
                gameState.endContinuousMovement()
                characterLandingOffset = .zero
                activeFall = fall
                visualPlayerState = fall.ledge
                characterPose = .walk
                characterMotionToken += 1
                return
            }
            if input.isActive && !gameState.isGrabbing {
                characterPose = .walk
                characterMotionToken += 1
            }

        case .ended, .cancelled:
            currentDirectionalInput = .zero
            if gameState.isAirborne { return }
            gameState.endContinuousMovement()
            characterPose = CharacterMotion.restingPose(
                isGrabbing: gameState.isGrabbing,
                isComplete: gameState.isComplete
            )
            characterMotionToken += 1
        }
    }

    private func startAirborneJump() {
        guard canReceiveTouchInput, !gameState.isAirborne,
              gameState.beginAirborneJump(input: currentDirectionalInput) else {
            return
        }
        gameState.endContinuousMovement()
        startAirborneSimulation()
    }

    private func startAirborneSimulation() {
        airborneTask?.cancel()
        if gameState.airborneMovement?.launchedByJump == true {
            characterPose = .jump
            characterMotionToken += 1
        }
        let launchElevation = gameState.player.elevation
        airborneTask = Task { @MainActor in
            var previous = Date.timeIntervalSinceReferenceDate
            while !Task.isCancelled && gameState.isAirborne {
                try? await Task.sleep(for: .milliseconds(8))
                let now = Date.timeIntervalSinceReferenceDate
                let delta = min(max(now - previous, 0), 0.05)
                previous = now
                let landed = gameState.updateAirborneMovement(
                    input: currentDirectionalInput,
                    deltaTime: delta
                )
                characterPose = gameState.airborneMovement?.phase == .descending
                    ? .fall : .jump
                if landed {
                    if gameState.player.elevation > launchElevation {
                        consumeTutorialEvent(.climbed)
                    }
                    characterPose = gameState.isComplete ? .celebrate : .land
                    characterMotionToken += 1
                    try? await Task.sleep(for: .milliseconds(160))
                    guard !Task.isCancelled else { return }
                    characterPose = CharacterMotion.restingPose(
                        isGrabbing: gameState.isGrabbing,
                        isComplete: gameState.isComplete
                    )
                    return
                }
            }
        }
    }





    private var rewindPulloutSwitchID: UUID? {
        guard case .pulloutSwitch(let activation) = rewindController.event?.gadget
        else { return nil }
        return activation.pulloutSwitch.id
    }

    private var rewindResetSwitchID: UUID? {
        guard case .resetSwitch(let activation) = rewindController.event?.gadget
        else { return nil }
        return activation.resetSwitch.id
    }

    private func requestSingleRewind() {
        guard !rewindController.isRewinding, !gameState.isAirborne,
              gameState.canUndo else { return }
        commitActiveMovementBeforeRewind()
        consumeTutorialEvent(.rewound)
        rewindTask?.cancel()
        rewindTask = Task { @MainActor in
            await rewindNextEvent()
        }
    }

    private func startContinuousRewind() {
        guard !isHoldingRewind, !gameState.isAirborne,
              gameState.canUndo else { return }
        commitActiveMovementBeforeRewind()
        consumeTutorialEvent(.rewound)
        isHoldingRewind = true
        rewindTask?.cancel()
        rewindTask = Task { @MainActor in
            while !Task.isCancelled && isHoldingRewind && gameState.canUndo {
                await rewindNextEvent()
                if !gameState.canUndo { break }
                try? await Task.sleep(
                    for: .seconds(RewindPresentationController.interEventDelay)
                )
            }
            isHoldingRewind = false
        }
    }

    /// Records any in-progress walk as its own history entry before rewinding,
    /// so the walk is undone first instead of being saved later with a
    /// "before" state that predates the rewind.
    private func commitActiveMovementBeforeRewind() {
        gameState.endContinuousMovement()
        currentDirectionalInput = .zero
    }

    private func stopContinuousRewind() {
        // Finish the current event at a safe boundary, then stop the loop.
        isHoldingRewind = false
    }

    private func rewindNextEvent() async {
        guard !rewindController.isRewinding,
              let transaction = gameState.rewindOne() else { return }
        cancelForwardPresentationForRewind()
        await rewindController.play(transaction)
        guard !Task.isCancelled else { return }
        rewindController.clearVisualOverride()
        characterPose = CharacterMotion.restingPose(
            isGrabbing: gameState.isGrabbing,
            isComplete: gameState.isComplete
        )
    }

    private func cancelForwardPresentationForRewind() {
        characterMotionToken += 1
        activeFall = nil
        activeManholeTraversal = nil
        activePulloutSwitchActivation = nil
        activeResetSwitchActivation = nil
        visualPlayerState = nil
        characterLandingOffset = .zero
        blockSparkleContact = nil
    }

    private func cancelRewindPresentation() {
        gameState.endContinuousMovement()
        airborneTask?.cancel()
        airborneTask = nil
        gameState.cancelAirborneMovement(restoreLaunch: true)
        currentDirectionalInput = .zero
        isHoldingRewind = false
        rewindTask?.cancel()
        rewindTask = nil
        rewindController.cancelAndReconcile(
            to: gameState.player,
            isGrabbing: gameState.isGrabbing
        )
        rewindController.clearVisualOverride()
    }

    private func visualLandingOffset(
        for direction: GridDirection
    ) -> SIMD3<Float> {
        let landingStepScale: Float = 0.4
        let depthStep = BoardRenderer.depthStep * landingStepScale
        switch direction {
        case .up:
            return [0, 0, -depthStep]
        case .down:
            return [0, 0, depthStep]
        case .left:
            return .zero
        case .right:
            return .zero
        }
    }

    private func moveButton(
        _ direction: GridDirection,
        symbol: String,
        label: String
    ) -> some View {
        Button {
            performAction(.move(direction))
        } label: {
            Image(systemName: symbol)
                .frame(width: 40, height: 34)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityLabel(label)
    }
    
    
}
