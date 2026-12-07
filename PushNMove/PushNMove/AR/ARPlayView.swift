import SwiftUI
import RealityKit
import ARKit
import UIKit

struct ARGameplayView: View {
    let level: Level
    let title: String

    @Environment(\.dismiss) private var dismiss
    @State private var gameState: GameState
    @State private var placement = ARPlacementStateMachine()
    @State private var previewTransform = ARBoardTransform()
    @State private var trackingMessage = "Move your phone slowly to find a flat, well-lit surface."
    @State private var lastInput = DirectionalInput.zero
    @State private var sessionRevision = 0
    @State private var adjustingBoard = false

    init(level: Level, title: String = "Puzzle") {
        self.level = level
        self.title = title
        _gameState = State(initialValue: GameState(level: level))
    }

    var body: some View {
        ZStack {
            if ARCapability.isSupported {
                ARGameplaySessionView(
                    level: level,
                    gameState: gameState,
                    placement: placement,
                    previewTransform: previewTransform,
                    onSurfaceDetected: { transform in
                        previewTransform = transform
                        _ = placement.apply(.surfaceDetected)
                        trackingMessage = "Surface found. Tap to place the puzzle."
                    },
                    onPlacement: { transform in
                        previewTransform = transform
                        if placement.apply(.place(transform)) {
                            trackingMessage = "Puzzle placed. Confirm placement, then play."
                        }
                    },
                    onTrackingMessage: { message, limited in
                        trackingMessage = message
                        if limited {
                            _ = placement.apply(.trackingLimited(message))
                        } else {
                            _ = placement.apply(.trackingNormal)
                        }
                    },
                    onTransformChanged: { transform in
                        previewTransform = transform
                        _ = placement.apply(.updateTransform(transform))
                    }
                )
                .ignoresSafeArea()
                .simultaneousGesture(adjustingBoard ? boardAdjustmentGesture : nil)
            } else {
                ARUnavailableView(message: ARCapability.simulatorFallbackMessage)
            }

            VStack(spacing: 12) {
                HStack {
                    Label(title, systemImage: "arkit")
                        .font(.headline)
                    Spacer()
                    Button("Exit AR") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel("Exit augmented reality")
                }
                .padding(.horizontal)
                .padding(.top, 8)

                Text(statusText)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityLabel(statusText)

                Spacer()

                if placement.isPlaced {
                    gameplayControls
                } else if ARCapability.isSupported {
                    placementControls
                } else {
                    Button("Play in normal 3D") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(.bottom, 12)
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            gameState.endContinuousMovement(cancelled: true)
            gameState.cancelAirborneMovement(restoreLaunch: true)
        }
    }

    private var statusText: String {
        switch placement.phase {
        case .unavailable(let message), .trackingLimited(let message), .interrupted(let message):
            return message
        default:
            return trackingMessage
        }
    }

    private var placementControls: some View {
        VStack(spacing: 8) {
            if case .surfaceDetected = placement.phase {
                Button("Tap the surface to place") {
                    // Placement is performed by the AR view's raycast tap.
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Tap the detected table or floor in the camera view")
            }
            Button("Cancel") { dismiss() }
                .buttonStyle(.bordered)
        }
    }

    private var gameplayControls: some View {
        VStack(spacing: 10) {
            if adjustingBoard {
                Text("Adjustment mode: pinch to resize and rotate to turn the board")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                Button("Lock placement") {
                    adjustingBoard = false
                    _ = placement.apply(.finishAdjustment)
                }
                .buttonStyle(.borderedProminent)
            } else {
                VisibleJoystickSurface(
                    enabled: placement.isPlaced,
                    sensitivity: 1,
                    deadZone: 0.15,
                    reducedMotion: false
                ) { input, phase, deltaTime in
                    lastInput = input
                    switch phase {
                    case .began:
                        gameState.beginContinuousMovement()
                        gameState.updateContinuousMovement(input, deltaTime: deltaTime)
                    case .changed:
                        gameState.updateContinuousMovement(input, deltaTime: deltaTime)
                        if gameState.isAirborne {
                            _ = gameState.updateAirborneMovement(input: input, deltaTime: deltaTime)
                        }
                    case .ended:
                        gameState.endContinuousMovement()
                        lastInput = .zero
                    case .cancelled:
                        gameState.endContinuousMovement(cancelled: true)
                        lastInput = .zero
                    }
                    sessionRevision &+= 1
                }
                .frame(maxWidth: 240, maxHeight: 150)
                .accessibilityLabel("AR movement joystick")
            }

            HStack(spacing: 8) {
                if !adjustingBoard {
                arActionButton("Jump", systemImage: "arrow.up") {
                    _ = gameState.beginAirborneJump(input: lastInput)
                    sessionRevision &+= 1
                }
                arActionButton(gameState.isGrabbing ? "Release" : "Grab", systemImage: "hand.tap") {
                    gameState.handle(gameState.isGrabbing ? .releaseGrab : .grab)
                    sessionRevision &+= 1
                }
                arActionButton("Push", systemImage: "arrow.right") {
                    gameState.handle(.push)
                    sessionRevision &+= 1
                }
                arActionButton("Pull", systemImage: "arrow.left") {
                    gameState.handle(.pull)
                    sessionRevision &+= 1
                }
                }
            }

            HStack(spacing: 8) {
                if !adjustingBoard {
                arActionButton("Undo", systemImage: "arrow.uturn.backward") {
                    _ = gameState.rewindOne()
                    sessionRevision &+= 1
                }
                arActionButton("Reset", systemImage: "gobackward") {
                    gameState.resetLevel()
                    sessionRevision &+= 1
                }
                }
                arActionButton(adjustingBoard ? "Cancel" : "Adjust", systemImage: "rotate.3d") {
                    adjustingBoard.toggle()
                    _ = placement.apply(adjustingBoard ? .beginAdjustment : .finishAdjustment)
                    if adjustingBoard { gameState.endContinuousMovement(cancelled: true) }
                }
                arActionButton("Reposition", systemImage: "move.3d") {
                    _ = placement.apply(.removePlacement)
                    trackingMessage = "Move your phone slowly to find a surface, then tap to place again."
                }
                arActionButton("Exit", systemImage: "xmark") { dismiss() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var boardAdjustmentGesture: some Gesture {
        SimultaneousGesture(
            MagnificationGesture().onChanged { value in
                let transform = previewTransform.changingScale(by: Float(value))
                previewTransform = transform
                _ = placement.apply(.updateTransform(transform))
                sessionRevision &+= 1
            },
            RotationGesture().onChanged { value in
                let transform = previewTransform.changingYaw(by: Float(value.radians))
                previewTransform = transform
                _ = placement.apply(.updateTransform(transform))
                sessionRevision &+= 1
            }
        )
    }

    private func arActionButton(
        _ label: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(label, systemImage: systemImage)
                .font(.caption)
                .frame(minWidth: 64, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityLabel(label)
    }
}

private struct ARUnavailableView: View {
    let message: String

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "arkit")
                .font(.system(size: 56))
            Text("AR unavailable")
                .font(.title2.bold())
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

private struct ARGameplaySessionView: UIViewRepresentable {
    let level: Level
    let gameState: GameState
    let placement: ARPlacementStateMachine
    let previewTransform: ARBoardTransform
    let onSurfaceDetected: (ARBoardTransform) -> Void
    let onPlacement: (ARBoardTransform) -> Void
    let onTrackingMessage: (String, Bool) -> Void
    let onTransformChanged: (ARBoardTransform) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero)
        view.automaticallyConfigureSession = false
        context.coordinator.attach(to: view)
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updateContent()
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        view.session.pause()
        coordinator.removeAnchor()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        var parent: ARGameplaySessionView
        weak var view: ARView?
        var anchor: AnchorEntity?
        var board: Entity?
        var tapRecognizer: UITapGestureRecognizer?

        init(_ parent: ARGameplaySessionView) {
            self.parent = parent
        }

        func attach(to view: ARView) {
            self.view = view
            view.session.delegate = self
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            view.addGestureRecognizer(recognizer)
            tapRecognizer = recognizer
        }

        @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let view, let result = view.raycast(
                from: recognizer.location(in: view),
                allowing: .estimatedPlane,
                alignment: .horizontal
            ).first else {
                return
            }

            let transform = ARBoardTransform(
                translation: SIMD3<Float>(
                    result.worldTransform.columns.3.x,
                    result.worldTransform.columns.3.y,
                    result.worldTransform.columns.3.z
                )
            )

            if parent.placement.isPlaced {
                return
            }
            if case .surfaceDetected = parent.placement.phase {
                parent.onPlacement(transform)
            } else {
                parent.onSurfaceDetected(transform)
            }
        }

        func updateContent() {
            guard parent.placement.isPlaced else { return }
            if anchor == nil {
                let newAnchor = AnchorEntity(world: parent.previewTransform.translation)
                let root = BoardRenderer.makeBoard(from: parent.level)
                root.transform.scale = SIMD3(repeating: parent.previewTransform.scale)
                root.position = SIMD3<Float>.zero
                root.addChild(CharacterActor.make(for: parent.gameState.player, in: parent.level))
                if let goal = parent.gameState.goal {
                    root.addChild(GoalFlag.make(for: goal, in: parent.level))
                }
                newAnchor.addChild(root)
                view?.scene.addAnchor(newAnchor)
                anchor = newAnchor
                board = root
            }

            guard let board else { return }
            board.transform.scale = SIMD3(repeating: parent.previewTransform.scale)
            board.transform.rotation = simd_quatf(angle: parent.previewTransform.yaw, axis: [0, 1, 0])
            GroupRenderer.sync(in: board, from: parent.gameState.level)
            if let actor = board.findEntity(named: CharacterActor.rootName) {
                CharacterActor.update(
                    actor,
                    for: parent.gameState.player,
                    in: parent.level,
                    isAtReachableSurface: parent.gameState.isGrabbing && parent.gameState.targetBlock != nil,
                    visualOffset: SIMD3(0, parent.gameState.airborneVerticalOffset, 0),
                    pose: .walk
                )
            }
            if let goal = parent.gameState.goal,
               let flag = board.findEntity(named: GoalFlag.rootName) {
                GoalFlag.sync(flag, for: goal, in: parent.level)
            }
        }

        func removeAnchor() {
            anchor?.removeFromParent()
            anchor = nil
            board = nil
        }

        func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
            switch camera.trackingState {
            case .normal:
                parent.onTrackingMessage("Tracking ready. Tap a detected surface to place the puzzle.", false)
            case .limited(let reason):
                parent.onTrackingMessage("Tracking limited: \(String(describing: reason)). Move slowly and improve lighting.", true)
            case .notAvailable:
                parent.onTrackingMessage("AR tracking is unavailable. Return to a well-lit surface.", true)
            }
        }

        func sessionWasInterrupted(_ session: ARSession) {
            parent.onTrackingMessage("AR session interrupted. Puzzle state is preserved; resume when ready.", true)
        }

        func session(_ session: ARSession, didFailWithError error: Error) {
            parent.onTrackingMessage("AR session failed: (error.localizedDescription)", true)
        }
    }
}
