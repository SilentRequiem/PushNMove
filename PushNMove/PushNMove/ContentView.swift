//
//  ContentView.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//



import SwiftUI
import RealityKit
import UIKit

struct ContentView: View {

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var gameState = LevelCatalog.makeGame(for: 1)
    @State private var selectedLevelID = 1
    @State private var showingLevelPicker = false
    @State private var levelProgress = LevelProgress()
    @State private var tutorialProgress = TutorialProgress()
    @State private var isTutorialActive = false
    @State private var showingDebugHUD = false
    @State private var showingEditor = false
    @State private var showingImageGenerator = false
    @State private var showingTextGenerator = false
    @State private var showingHintPanel = false
    @State private var editorDraft = LevelEditorDraft()
    @State private var showingSavedLevels = false
    @State private var showingQRImport = false
    @State private var incomingSharedCode = ""
    @State private var incomingLevelFileData: Data?
    @State private var customLevelLibrary = CustomLevelLibrary()
    @State private var customLevelTitle = "Custom Level: Playtest"
    @State private var boardSceneRevision = 0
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
    @State private var tapNavigation = TapNavigationController()
    @State private var navigationTask: Task<Void, Never>?
    @State private var controlPreferences = ControlPreferences()
    @State private var controllerManager = ControllerManager()
    @State private var controllerInterpreter = ControllerGameplayInterpreter()
    @State private var showingControlSettings = false
    @AppStorage("PushNMove.cameraTrackingMode.v1")
    private var cameraTrackingModeRaw = CameraTrackingMode.fixed.rawValue

    private var selectedControlMode: GameControlMode {
        controlPreferences.controlMode
    }

    private var cameraTrackingMode: CameraTrackingMode {
        CameraTrackingMode(rawValue: cameraTrackingModeRaw) ?? .fixed
    }

    private var usingInvisibleControls: Bool {
        selectedControlMode == .invisible
    }

    private var usingClassicButtons: Bool {
        selectedControlMode == .buttons
    }

    private var usingVisibleJoystick: Bool {
        selectedControlMode == .joystick
    }

    private var usingTapToMove: Bool {
        selectedControlMode == .tapToMove
    }

    private var canReceiveTouchInput: Bool {
        !showingLevelPicker && !showingEditor && !showingImageGenerator && !showingTextGenerator && !showingSavedLevels
            && !showingQRImport && !showingControlSettings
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

                // Shows the block currently being targeted.
                let targetMarker = ModelEntity(
                    mesh: .generateSphere(radius: 0.013),
                    materials: [
                        SimpleMaterial(
                            color: .white,
                            roughness: 0.4,
                            isMetallic: false
                        )
                    ]
                )

                targetMarker.name = "TargetMarker"
                targetMarker.isEnabled = false
                board.addChild(targetMarker)

                let destinationMarker = ModelEntity(
                    mesh: .generateCylinder(height: 0.004, radius: 0.025),
                    materials: [UnlitMaterial(color: .systemMint.withAlphaComponent(0.8))]
                )
                destinationMarker.name = "TapDestinationMarker"
                destinationMarker.isEnabled = false
                board.addChild(destinationMarker)
                board.addChild(TapSceneSelection.makeLayer(for: gameState.level))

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
                TapSceneSelection.sync(in: board, from: level)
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
                        isAtReachableSurface: activeFall == nil
                            && gameState.isGrabbing && target != nil
                            && characterLandingOffset == .zero,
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

                
                // Position the marker using the grid, not individual meshes.
                if let marker = board.findEntity(
                    named: "TargetMarker"
                ) {
                    if let target,
                       let cell = level.cell(
                        x: target.x,
                        y: target.y
                       ) {

                        marker.isEnabled = true

                        let center = BoardRenderer.blockCenter(
                            x: target.x,
                            y: target.y,
                            in: level
                        )

                        let half = (
                            BoardRenderer.blockSize
                            + BoardRenderer.blockGap
                        ) / 2

                        switch playerState.facing {
                        case .up:
                            marker.position = [
                                center.x,
                                center.y,
                                BoardRenderer.frontZ(
                                    for: cell.pullDepth
                                ) + 0.018
                            ]

                        case .left:
                            marker.position = [
                                center.x + half + 0.018,
                                center.y,
                                Float(playerState.depth)
                                    * BoardRenderer.depthStep
                            ]

                        case .right:
                            marker.position = [
                                center.x - half - 0.018,
                                center.y,
                                Float(playerState.depth)
                                    * BoardRenderer.depthStep
                            ]

                        case .down:
                            marker.isEnabled = false
                        }
                    } else {
                        marker.isEnabled = false
                    }
                }

                if let marker = board.findEntity(named: "TapDestinationMarker") {
                    if usingTapToMove, let selected = tapNavigation.selectedTarget {
                        marker.isEnabled = true
                        marker.position = TapSceneSelection.markerPosition(
                            for: selected, in: level
                        )
                        marker.components.set(OpacityComponent(
                            opacity: tapNavigation.isUnreachable ? 0.35 : 0.9
                        ))
                    } else {
                        marker.isEnabled = false
                    }
                }
            }
            .gesture(
                SpatialTapGesture()
                    .targetedToAnyEntity()
                    .onEnded { value in
                        guard usingTapToMove, canReceiveTouchInput else { return }
                        guard let point = value.unproject(
                            \.location, to: .scene
                        ) else { return }
                        handleSceneTap(
                            entityName: value.entity.name,
                            point: point
                        )
                    }
            )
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

            if usingVisibleJoystick {
                VStack {
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom, spacing: 18) {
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

                        Spacer(minLength: 12)

                        VStack(spacing: 12) {
                            Button {
                                performAction(.jump)
                            } label: {
                                Label("Jump", systemImage: "arrow.up")
                                    .labelStyle(.titleAndIcon)
                                    .frame(width: 86, height: 44)
                            }
                            .tint(.cyan)
                            .accessibilityLabel("Jump")

                            Button {
                                performAction(
                                    gameState.isGrabbing ? .releaseGrab : .grab
                                )
                            } label: {
                                Label(
                                    gameState.isGrabbing ? "Release" : "Grab",
                                    systemImage: gameState.isGrabbing
                                        ? "hand.raised.fill" : "hand.point.up.fill"
                                )
                                .labelStyle(.titleAndIcon)
                                .frame(width: 86, height: 44)
                            }
                            .tint(gameState.isGrabbing ? .mint : .blue)
                            .disabled(
                                !gameState.isGrabbing && !gameState.canGrab
                            )
                            .accessibilityLabel(
                                gameState.isGrabbing
                                    ? "Release block" : "Grab block"
                            )
                        }
                        .font(.caption.bold())
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 148)
                    .opacity(controlPreferences.controlOpacity)
                    .environment(
                        \.layoutDirection,
                        controlPreferences.handedness == .right ? .leftToRight : .rightToLeft
                    )
                }
                .allowsHitTesting(canReceiveTouchInput)
                .id(boardSceneRevision)
            }

            if usingTapToMove {
                TapContextualControls(
                    isGrabbing: gameState.isGrabbing,
                    canGrab: gameState.canGrab,
                    canPush: gameState.canPush,
                    canPull: gameState.canPull,
                    hasBlockSelection: {
                        if case .blockFace = tapNavigation.selectedTarget { return true }
                        return false
                    }(),
                    isUnreachable: tapNavigation.isUnreachable,
                    handedness: controlPreferences.handedness,
                    controlScale: controlPreferences.controlScale,
                    controlOpacity: controlPreferences.controlOpacity,
                    onAction: performAction,
                    onCancelNavigation: { cancelTapNavigation() }
                )
            }

            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    Text("Push N' Move")
                        .font(.headline)

                    Button("Play") {
                        showingLevelPicker = true
                    }
                    .buttonStyle(.bordered)

                    Menu {
                        Button {
                            showingImageGenerator = true
                        } label: {
                            Label("Create from Image", systemImage: "photo.badge.plus")
                        }

                        Button {
                            showingTextGenerator = true
                        } label: {
                            Label("Create from Text", systemImage: "text.bubble")
                        }

                        Button {
                            showingHintPanel = true
                        } label: {
                            Label("Hint", systemImage: "lightbulb")
                        }

                        Button {
                            showingEditor = true
                        } label: {
                            Label("Create Manually", systemImage: "square.and.pencil")
                        }
                    } label: {
                        Text("Create")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityHint("Choose image generation or the manual level editor")

                    Button("My Levels") {
                        showingSavedLevels = true
                    }
                    .buttonStyle(.bordered)

                    Button {
                        incomingSharedCode = ""
                        showingQRImport = true
                    } label: {
                        Image(systemName: "qrcode.viewfinder")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Scan QR Level")

                    Spacer()

                    Text("\(levelProgress.completedCount)/\(LevelCatalog.levels.count) cleared")
                        .font(.caption)
                        .foregroundStyle(.mint)

                    Menu {
                        Picker("Controls", selection: $controlPreferences.controlMode) {
                            ForEach(GameControlMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }

                        Button {
                            prepareToPresentControlSettings()
                        } label: {
                            Label("Controls & Accessibility", systemImage: "accessibility")
                        }

                        Button {
                            incomingSharedCode = ""
                            showingQRImport = true
                        } label: {
                            Label("Import QR Level", systemImage: "qrcode.viewfinder")
                        }

                        Button {
                            showingDebugHUD.toggle()
                        } label: {
                            Label(
                                showingDebugHUD ? "Hide Debug HUD" : "Show Debug HUD",
                                systemImage: "ladybug"
                            )
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                            .accessibilityLabel("Options")
                    }
                }
                .foregroundStyle(.white)
                .padding(.top, 12)

                Text(
                    selectedLevelID == 0
                        ? customLevelTitle
                        : "Training \(selectedLevelID): \(LevelCatalog.title(for: selectedLevelID))"
                )
                .font(.headline)
                .foregroundStyle(.white)

                if usingInvisibleControls {
                    Text("Left drag: Move  ·  Right tap: Jump  ·  Right hold: Grab")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.65))
                }
                if usingVisibleJoystick {
                    Text("Drag stick: Move  ·  Jump button  ·  Grab toggles grip")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                }

                if showingDebugHUD {
                    Text(LevelCatalog.objective(for: selectedLevelID))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))

                    Text(
                        "Depth \(gameState.player.depth) | Height \(gameState.player.elevation)"
                    )
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                }


                if gameState.isComplete {
                    HStack(spacing: 12) {
                        Text("LEVEL COMPLETE!")
                            .font(.headline.bold())
                            .foregroundStyle(.green)

                        if selectedLevelID > 0,
                           let next = LevelCatalog.nextID(
                            after: selectedLevelID
                           ) {
                            Button("Next Level") {
                                loadLevel(next)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(10)
                    .background(
                        .black.opacity(0.85),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                }

                Spacer()

                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            Text("Moves: \(gameState.moveCount)")

                            if let best = levelProgress.bestMoves(for: selectedLevelID) {
                                Text("Best: \(best)")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.white)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(
                            "Moves: \(gameState.moveCount)" +
                            (levelProgress.bestMoves(for: selectedLevelID).map { ", best: \($0)" } ?? "")
                        )

                        Text(gameState.statusText)
                            .font(.caption)
                            .foregroundStyle(gameState.isGrabbing ? .mint : .white)
                            .accessibilityLabel(gameState.statusText)

                        if showingDebugHUD {
                            Text(
                                gameState.targetPullDepth.map {
                                    "Target: \(gameState.targetGroupCount) blocks | Depth: \($0) / 3"
                                } ?? "No block in reach"
                            )
                            .font(.caption)
                            .foregroundStyle(.white)

                            Text("History: \(gameState.historyCount)")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.75))
                        }

                        HStack(spacing: 8) {
                            if usingClassicButtons {
                                Button(gameState.isGrabbing ? "Release" : "Grab") {
                                    performAction(
                                        gameState.isGrabbing ? .releaseGrab : .grab
                                    )
                                }
                                .disabled(!gameState.isGrabbing && !gameState.canGrab)

                                Button("Jump") {
                                    performAction(.jump)
                                }
                            }

                            RewindPressControl(
                                enabled: gameState.canUndo,
                                onTap: requestSingleRewind,
                                onHoldStart: startContinuousRewind,
                                onHoldEnd: stopContinuousRewind
                            ) {
                                Text("Rewind")
                                    .font(.callout.weight(.semibold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .foregroundStyle(.white)
                                    .background(.blue, in: Capsule())
                            }

                            Button("Reset") {
                                performAction(.reset)
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        // Temporary direct buttons for comparing old and new
                        // mechanics. Normal play uses Grab plus movement arrows.
                        if showingDebugHUD {
                            HStack(spacing: 8) {
                                Button("Push (debug)") {
                                    performAction(.push)
                                }
                                .disabled(!gameState.canPush)

                                Button("Pull (debug)") {
                                    performAction(.pull)
                                }
                                .disabled(!gameState.canPull)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(12)
                    .background(
                        .black.opacity(0.8),
                        in: RoundedRectangle(cornerRadius: 14)
                    )

                    Spacer(minLength: 12)

                    HStack(spacing: 8) {
                        Button {
                            cameraMode = cameraMode.next
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "view.3d")
                                    .font(.title3)
                                Text(cameraMode.title)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .frame(minWidth: 60, minHeight: 44)
                        }
                        .accessibilityLabel(
                            "Perspective: \(cameraMode.title)"
                        )
                        .accessibilityHint(
                            "Switches between front, left, and right camera views."
                        )

                        Button {
                            let next = cameraTrackingMode.next
                            cameraTrackingModeRaw = next.rawValue
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: cameraTrackingMode == .fixed
                                    ? "rectangle.center.inset.filled"
                                    : "figure.walk.motion")
                                    .font(.title3)
                                Text(cameraTrackingMode.title)
                                    .font(.caption2)
                            }
                            .frame(minWidth: 58, minHeight: 44)
                        }
                        .accessibilityLabel(
                            "Camera tracking: \(cameraTrackingMode.title)"
                        )
                        .accessibilityHint(
                            "Switches between full-puzzle and character-follow views."
                        )
                    }
                    .buttonStyle(.borderedProminent)

                    if usingClassicButtons {
                        VStack(spacing: 4) {
                            moveButton(
                                .up,
                                symbol: "arrow.up",
                                label: "Move toward wall"
                            )

                            HStack(spacing: 4) {
                                moveButton(
                                    .left,
                                    symbol: "arrow.left",
                                    label: "Move left"
                                )

                                moveButton(
                                    .down,
                                    symbol: "arrow.down",
                                    label: "Move away from wall"
                                )

                                moveButton(
                                    .right,
                                    symbol: "arrow.right",
                                    label: "Move right"
                                )
                            }
                        }
                    }
                }
                .environment(
                    \.layoutDirection,
                    usingClassicButtons && controlPreferences.handedness == .left
                        ? .rightToLeft : .leftToRight
                )
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
        }
        .overlay(alignment: .topLeading) {
            if isTutorialActive, let step = tutorialProgress.currentStep {
                TutorialObjectiveView(
                    step: step,
                    onSkip: { tutorialProgress.skip(); isTutorialActive = false },
                    onRestart: { startTutorial() }
                )
                .padding(.top, 72)
                .padding(.leading, 16)
                .frame(maxWidth: 360, alignment: .leading)
            }
        }
        .sheet(isPresented: $showingLevelPicker) {
            CampaignNavigationView(
                progress: levelProgress,
                onSelectLevel: { id in loadLevel(id) },
                onOpenTutorial: { startTutorial() }
            )
        }
        .sheet(isPresented: $showingEditor) {
            NavigationStack {
                List(LevelCatalog.levels) { entry in
                    Button {
                        loadLevel(entry.id)
                        showingLevelPicker = false
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Training \(entry.id): \(entry.title)")
                                    .font(.headline)

                                Spacer()

                                if levelProgress.isComplete(entry.id) {
                                    Label(
                                        "Cleared",
                                        systemImage: "checkmark.circle.fill"
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.green)
                                }
                            }

                            Text(entry.description)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            if let best = levelProgress.bestMoves(for: entry.id) {
                                Text("Best: \(best) moves")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .navigationTitle("Select Level")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Close") {
                            showingLevelPicker = false
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditor) {
            LevelEditorView(
                draft: $editorDraft,
                library: customLevelLibrary
            ) { draft in
                playtestDraft(draft)
            }
        }
        .sheet(isPresented: $showingHintPanel) {
            GameplayHintPanel(snapshot: CurrentGameplaySnapshot.capture(from: gameState))
        }
        .sheet(isPresented: $showingTextGenerator) {
            TextPuzzleGeneratorView { draft in
                editorDraft = draft
                showingTextGenerator = false
                Task { @MainActor in
                    await Task.yield()
                    showingEditor = true
                }
            } onPlay: { draft in
                showingTextGenerator = false
                playtestDraft(draft)
            }
        }
        .sheet(isPresented: $showingImageGenerator) {
            ImagePuzzleGeneratorView({ draft in
                editorDraft = draft
                showingImageGenerator = false
                Task { @MainActor in
                    await Task.yield()
                    showingEditor = true
                }
            }, onPlay: { draft in
                showingImageGenerator = false
                playtestDraft(draft)
            })
        }
        .sheet(isPresented: $showingSavedLevels) {
            SavedLevelsView(
                library: customLevelLibrary,
                actionLabel: "Play"
            ) { saved in
                playSavedLevel(saved)
            }
        }
        .sheet(isPresented: $showingQRImport) {
            LevelImportView(
                library: customLevelLibrary,
                initialCode: incomingSharedCode,
                initialFileData: incomingLevelFileData
            ) { saved in
                playSavedLevel(saved)
                showingQRImport = false
                incomingSharedCode = ""
                incomingLevelFileData = nil
            }
        }
        .sheet(isPresented: $showingControlSettings, onDismiss: cancelActiveControlInput) {
            ControlsAccessibilitySettingsView(preferences: controlPreferences)
        }
        .onOpenURL { url in
            if url.isFileURL && url.pathExtension.lowercased() == "pnm" {
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if hasAccess {
                        url.stopAccessingSecurityScopedResource()
                    }
                }

                // Read before the security scope ends. Large files are
                // rejected by the importer instead of being fully loaded.
                let size = (try? url.resourceValues(
                    forKeys: [.fileSizeKey]
                ).fileSize) ?? 0

                if size > LevelFileCodec.maxFileBytes {
                    incomingLevelFileData = Data(
                        repeating: 0,
                        count: LevelFileCodec.maxFileBytes + 1
                    )
                } else {
                    incomingLevelFileData = (try? Data(contentsOf: url)) ?? Data()
                }
                incomingSharedCode = ""
                showingQRImport = true
                return
            }

            guard let code = LevelDeepLink.code(from: url.absoluteString) else {
                return
            }

            incomingLevelFileData = nil
            incomingSharedCode = code
            showingQRImport = true
        }
        .task(id: controlPreferences.controllerEnabled) {
            guard controlPreferences.controllerEnabled else { return }
            while !Task.isCancelled {
                let mapper = ControllerInputMapper(
                    deadZone: controlPreferences.analogDeadZone,
                    sensitivity: controlPreferences.analogSensitivity
                )
                if let snapshot = controllerManager.readSnapshot(using: mapper) {
                    for action in controllerInterpreter.actions(from: snapshot, using: mapper) {
                        handleControllerAction(action)
                    }
                } else {
                    controllerInterpreter.reset()
                    controllerManager.cancelHeldInputs()
                    if currentDirectionalInput.isActive {
                        handleDirectionalInput(.zero, phase: .ended, deltaTime: 0)
                    }
                }
                try? await Task.sleep(for: .milliseconds(32))
            }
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
        .onChange(of: gameState.isComplete) { _, completed in
            if completed {
                cancelTapNavigation()
                HapticFeedbackRouter.play(
                    .success,
                    enabled: controlPreferences.hapticsEnabled
                )
                AudioManager.shared.play(.completion)
                levelProgress.recordCompletion(
                    levelID: selectedLevelID,
                    moves: gameState.moveCount
                )
            }
        }
        .task {
            AudioManager.shared.start(using: controlPreferences)
        }
        .onChange(of: scenePhase) { _, phase in
            AudioManager.shared.setAppActive(phase == .active)
            if phase != .active {
                cancelTapNavigation()
                cancelRewindPresentation()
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
        .onChange(of: controlPreferences.masterVolume) { _, _ in AudioManager.shared.updateSettings() }
        .onChange(of: controlPreferences.musicVolume) { _, _ in AudioManager.shared.updateSettings() }
        .onChange(of: controlPreferences.soundEffectsVolume) { _, _ in AudioManager.shared.updateSettings() }
        .onChange(of: controlPreferences.audioMuted) { _, _ in AudioManager.shared.updateSettings() }
        .onDisappear {
            cancelTapNavigation()
            cancelRewindPresentation()
            AudioManager.shared.stop()
        }
    }

    /// Loading a level also gives it fresh Undo history.
    private func loadLevel(_ id: Int) {
        cancelTapNavigation()
        cancelRewindPresentation()
        selectedLevelID = id
        gameState = LevelCatalog.makeGame(for: id)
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

    private func prepareToPresentControlSettings() {
        cancelActiveControlInput()
        showingControlSettings = true
    }

    private func cancelActiveControlInput() {
        cancelTapNavigation()
        gameState.endContinuousMovement(cancelled: true)
        currentDirectionalInput = .zero
        isHoldingRewind = false
        rewindTask?.cancel()
        rewindTask = nil
        if gameState.isGrabbing {
            gameState.handle(.releaseGrab)
            characterPose = .idle
            characterMotionToken += 1
        }
    }

    private func playtestDraft(_ draft: LevelEditorDraft) {
        cancelTapNavigation()
        cancelRewindPresentation()
        customLevelTitle = "Custom Level: Playtest"
        selectedLevelID = 0
        gameState = draft.makeGame()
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
        showingEditor = false
    }

    private func playSavedLevel(_ saved: SavedCustomLevel) {
        cancelTapNavigation()
        cancelRewindPresentation()
        customLevelTitle = saved.name
        selectedLevelID = 0
        gameState = saved.makeGame()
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
        showingSavedLevels = false
    }

    private func startTutorial() {
        tutorialProgress.restart()
        isTutorialActive = true
        loadLevel(TutorialCatalog.steps.first?.levelID ?? 1)
    }

    private func consumeTutorialEvent(_ event: TutorialEvent) {
        guard isTutorialActive else { return }
        _ = tutorialProgress.consume(event)
        if tutorialProgress.isFinished {
            isTutorialActive = false
        }
    }

    private func performAction(_ action: PlayerAction) {
        let launchInput = currentDirectionalInput
        cancelTapNavigation(clearSelection: false, preserveInput: true)
        currentDirectionalInput = launchInput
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
        characterLandingOffset = .zero
        let contactBefore = gameState.targetBlock.map { target in
            BlockSparkleContact(
                cell: GridCellPosition(x: target.x, y: target.y),
                facing: before.facing,
                playerDepth: before.depth
            )
        }

        gameState.handle(action)
        playAudio(for: action, before: before, beforeLevel: beforeLevel, heldBefore: heldBefore)

        if isTutorialActive {
            switch action {
            case .move:
                if before.elevation < gameState.player.elevation { consumeTutorialEvent(.climbed) }
                if before != gameState.player { consumeTutorialEvent(.moved) }
            case .grab:
                if !heldBefore && gameState.isGrabbing { consumeTutorialEvent(.grabbed) }
            case .pull, .push:
                if beforeLevel != gameState.level { consumeTutorialEvent(.extended) }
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

    private func playAudio(
        for action: PlayerAction,
        before: PlayerState,
        beforeLevel: Level,
        heldBefore: Bool
    ) {
        switch action {
        case .move where before != gameState.player:
            AudioManager.shared.play(.walk)
        case .jump:
            AudioManager.shared.play(.jump)
        case .grab where !heldBefore && gameState.isGrabbing:
            AudioManager.shared.play(.grab)
        case .releaseGrab where heldBefore:
            AudioManager.shared.play(.release)
        case .push where beforeLevel != gameState.level:
            AudioManager.shared.play(.blockExtend)
        case .pull where beforeLevel != gameState.level:
            AudioManager.shared.play(.blockRetract)
        case .reset:
            AudioManager.shared.play(.resetSwitch)
        default:
            break
        }
        if gameState.lastManholeTraversal != nil {
            AudioManager.shared.play(.manhole)
        } else if gameState.lastPulloutSwitchActivation != nil {
            AudioManager.shared.play(.pulloutSwitch)
        } else if gameState.lastResetSwitchActivation != nil {
            AudioManager.shared.play(.resetSwitch)
        }
    }

    private func handleControllerAction(_ action: ControllerAction) {
        guard controlPreferences.controllerEnabled else { return }
        switch action {
        case .move(let vector):
            let input = DirectionalInput(x: Float(vector.x), y: Float(-vector.y))
            handleDirectionalInput(
                input,
                phase: input.isActive ? (currentDirectionalInput.isActive ? .changed : .began) : .ended,
                deltaTime: 0.032
            )
        case .jump:
            performAction(.jump)
        case .grab:
            performAction(gameState.isGrabbing ? .releaseGrab : .grab)
        case .releaseGrab:
            if gameState.isGrabbing { performAction(.releaseGrab) }
        case .interact:
            performAction(gameState.isGrabbing ? .releaseGrab : .grab)
        case .undo:
            performAction(.undo)
        case .rewind(let isPressed):
            if isPressed { startContinuousRewind() } else { stopContinuousRewind() }
        case .pause:
            cancelActiveControlInput()
            showingControlSettings = true
        case .hint:
            showingHintPanel = true
        case .adjustCamera(let vector):
            if abs(vector.x) > abs(vector.y) {
                cameraMode = vector.x > 0 ? .right : .left
            }
        case .cycleCamera:
            cameraMode = cameraMode.next
        }
    }

    private func handleDirectionalInput(
        _ input: DirectionalInput,
        phase: ContinuousInputPhase,
        deltaTime: TimeInterval
    ) {
        switch phase {
        case .began:
            cancelTapNavigation()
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
            gameState.updateContinuousMovement(input, deltaTime: deltaTime)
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

    private func handleSceneTap(entityName: String, point: SIMD3<Float>) {
        guard let rawTarget = TapSceneSelection.resolve(
            entityName: entityName,
            hitPoint: point,
            level: gameState.level
        ) else {
            cancelTapNavigation()
            return
        }
        let target = contextualTarget(from: rawTarget)
        if gameState.isAirborne {
            let offset = target.destination - SIMD2<Float>(
                gameState.player.preciseColumn,
                gameState.player.preciseDepth
            )
            currentDirectionalInput = DirectionalInput(x: offset.x, y: -offset.y)
            return
        }
        guard !gameState.isGrabbing else {
            tapNavigation.select(target, route: .unreachable)
            return
        }

        navigationTask?.cancel()
        gameState.endContinuousMovement()
        let start = SIMD2<Float>(
            gameState.player.preciseColumn,
            gameState.player.preciseDepth
        )
        let route: NavigationResult
        if target.elevation == gameState.player.elevation {
            route = TapRoutePlanner.route(
                in: gameState.level,
                from: start,
                to: target.destination,
                elevation: gameState.player.elevation
            )
        } else {
            route = .unreachable
        }
        tapNavigation.select(target, route: route)
        guard case .ready(let waypoints) = route, !waypoints.isEmpty else {
            HapticFeedbackRouter.play(.warning, enabled: controlPreferences.hapticsEnabled)
            return
        }
        startTapNavigation()
    }

    private func contextualTarget(
        from target: SceneSelectionTarget
    ) -> SceneSelectionTarget {
        let destination = target.destination
        if let reset = gameState.level.resetSwitches.first(where: {
            simd_distance(destination, [Float($0.column), Float($0.depth)]) <= 0.42
        }) {
            return .gadget(
                position: [Float(reset.column), Float(reset.depth)], elevation: 0
            )
        }
        for manhole in gameState.level.manholes {
            guard let cell = gameState.level.cell(x: manhole.column, y: manhole.row),
                  cell.isOccupied else { continue }
            let position = SIMD2<Float>(
                Float(manhole.column), Float(cell.pullDepth)
            )
            if simd_distance(destination, position) <= 0.42 {
                return .gadget(
                    position: position,
                    elevation: gameState.level.height - manhole.row
                )
            }
        }
        for pulloutSwitch in gameState.level.pulloutSwitches {
            guard let cell = gameState.level.cell(
                x: pulloutSwitch.column, y: pulloutSwitch.row
            ), cell.isOccupied else { continue }
            let position = SIMD2<Float>(
                Float(pulloutSwitch.column), Float(cell.pullDepth)
            )
            if simd_distance(destination, position) <= 0.42 {
                return .gadget(
                    position: position,
                    elevation: gameState.level.height - pulloutSwitch.row
                )
            }
        }
        if let goal = gameState.goal {
            let goalDepth: Float
            if let cell = goal.flagBlockCell(in: gameState.level),
               let block = gameState.level.cell(x: cell.x, y: cell.y),
               block.pullDepth > 0 {
                goalDepth = Float(block.pullDepth)
            } else {
                goalDepth = Float(goal.depth)
            }
            let goalPosition = SIMD2<Float>(Float(goal.column), goalDepth)
            if simd_distance(destination, goalPosition) <= 0.42 {
                return .goal(position: goalPosition, elevation: goal.elevation)
            }
        }
        return target
    }

    private func startTapNavigation() {
        navigationTask?.cancel()
        let revision = tapNavigation.revision
        let plannedLevel = gameState.level
        gameState.beginContinuousMovement()
        characterPose = .walk
        characterMotionToken += 1
        navigationTask = Task { @MainActor in
            var previous = Date.timeIntervalSinceReferenceDate
            var stationaryTicks = 0
            var previousPosition = SIMD2<Float>(
                gameState.player.preciseColumn,
                gameState.player.preciseDepth
            )
            while !Task.isCancelled,
                  tapNavigation.revision == revision,
                  tapNavigation.isNavigating,
                  !gameState.isComplete {
                guard gameState.level == plannedLevel,
                      let waypoint = tapNavigation.waypoints.first else {
                    cancelTapNavigation()
                    return
                }
                let current = SIMD2<Float>(
                    gameState.player.preciseColumn,
                    gameState.player.preciseDepth
                )
                let offset = waypoint - current
                if simd_length(offset) <= TapRoutePlanner.arrivalTolerance {
                    tapNavigation.reachedWaypoint()
                    continue
                }
                guard TapRoutePlanner.segmentIsSafe(
                    from: current,
                    to: current + simd_normalize(offset) * 0.06,
                    elevation: gameState.player.elevation,
                    in: gameState.level
                ) else {
                    cancelTapNavigation(clearSelection: false)
                    HapticFeedbackRouter.play(.warning, enabled: controlPreferences.hapticsEnabled)
                    return
                }

                let input = DirectionalInput(x: offset.x, y: -offset.y)
                currentDirectionalInput = input
                try? await Task.sleep(for: .milliseconds(16))
                let now = Date.timeIntervalSinceReferenceDate
                let delta = min(max(now - previous, 0), 0.05)
                previous = now
                gameState.updateContinuousMovement(input, deltaTime: delta)

                let updated = SIMD2<Float>(
                    gameState.player.preciseColumn,
                    gameState.player.preciseDepth
                )
                stationaryTicks = simd_distance(updated, previousPosition) < 0.0005
                    ? stationaryTicks + 1 : 0
                previousPosition = updated
                if stationaryTicks > 30 || gameState.isAirborne {
                    cancelTapNavigation(clearSelection: false)
                    return
                }
            }
            guard !Task.isCancelled, tapNavigation.revision == revision else { return }
            gameState.endContinuousMovement()
            currentDirectionalInput = .zero
            characterPose = CharacterMotion.restingPose(
                isGrabbing: gameState.isGrabbing,
                isComplete: gameState.isComplete
            )
            HapticFeedbackRouter.play(.lightImpact, enabled: controlPreferences.hapticsEnabled)
        }
    }

    private func cancelTapNavigation(
        clearSelection: Bool = true,
        preserveInput: Bool = false
    ) {
        navigationTask?.cancel()
        navigationTask = nil
        if tapNavigation.isNavigating {
            gameState.endContinuousMovement()
        }
        tapNavigation.cancel(clearSelection: clearSelection)
        if !preserveInput { currentDirectionalInput = .zero }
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
        cancelTapNavigation()
        guard !rewindController.isRewinding, gameState.canUndo else { return }
        rewindTask?.cancel()
        rewindTask = Task { @MainActor in
            await rewindNextEvent()
        }
    }

    private func startContinuousRewind() {
        cancelTapNavigation()
        guard !isHoldingRewind, gameState.canUndo else { return }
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

#Preview {
    ContentView()
}
