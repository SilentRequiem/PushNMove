import SwiftUI
import RealityKit
import ARKit
import UIKit

/// Camera-feed-only AR presentation. The earlier playable AR surface remains
/// available as ARGameplayView for future work but is not exposed here.
struct ARPlayView: View {
    let level: Level
    let title: String

    @Environment(\.dismiss) private var dismiss
    @State private var placement = ARPlacementStateMachine()
    @State private var transform: ARBoardTransform
    @State private var message = "Move your iPhone slowly to find a flat, well-lit surface."
    @State private var isAdjusting = false

    init(level: Level, title: String = "Puzzle") {
        self.level = level
        self.title = title
        _transform = State(initialValue: ARBoardTransform(scale: ARPreviewSizing.scale(for: level)))
    }

    private var canStartAR: Bool {
        ARCapability.isSupported && !ARCapability.cameraPermissionDenied
    }

    var body: some View {
        ZStack {
            if !ARCapability.isSupported {
                ARPreviewFallback(message: ARCapability.simulatorFallbackMessage, dismiss: dismiss)
            } else if ARCapability.cameraPermissionDenied {
                ARPreviewFallback(message: ARCapability.cameraPermissionMessage, dismiss: dismiss)
            } else {
                ARPreviewSessionView(
                    level: level,
                    placement: placement,
                    transform: transform,
                    onSurfaceFound: { proposed in
                        transform = proposed
                        _ = placement.apply(.surfaceDetected)
                        message = "Surface found. Tap the surface to preview your puzzle."
                    },
                    onPlacement: { proposed in
                        transform = proposed
                        if placement.apply(.place(proposed)) {
                            message = "Puzzle placed. Use the compact controls to adjust or reposition it."
                        }
                    },
                    onTrackingUpdate: { trackingMessage, limited in
                        message = trackingMessage
                        if limited {
                            _ = placement.apply(.trackingLimited(trackingMessage))
                        } else {
                            _ = placement.apply(.trackingNormal)
                        }
                    }
                )
                .ignoresSafeArea()
                .allowsHitTesting(!isAdjusting)
                .simultaneousGesture(isAdjusting ? adjustmentGesture : nil)
            }

            VStack(spacing: 8) {
                HStack {
                    Label(title.isEmpty ? "AR Puzzle Preview" : title, systemImage: "arkit")
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel("Done with AR puzzle preview")
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                if canStartAR {
                    Text(statusMessage)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.thinMaterial, in: Capsule())
                        .accessibilityLabel(statusMessage)
                }

                Spacer()

                if canStartAR {
                    controls
                }
            }
            .padding(.bottom, 10)
        }
        .preferredColorScheme(.dark)
    }

    private var statusMessage: String {
        switch placement.phase {
        case .trackingLimited(let trackingMessage), .interrupted(let trackingMessage):
            return trackingMessage
        case .surfaceDetected:
            return "Surface found. Tap to place the preview."
        case .placed, .adjusting:
            return isAdjusting ? "Adjustment mode: pinch to resize or rotate the puzzle." : message
        default:
            return message
        }
    }

    private var controls: some View {
        VStack(spacing: 6) {
            if case .surfaceDetected = placement.phase {
                Text("Tap the detected surface")
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.thinMaterial, in: Capsule())
            }

            HStack(spacing: 8) {
                previewButton("Resize", systemImage: "arrow.up.left.and.arrow.down.right") {
                    isAdjusting = true
                    _ = placement.apply(.beginAdjustment)
                }
                previewButton("Rotate", systemImage: "rotate.right") {
                    isAdjusting = true
                    _ = placement.apply(.beginAdjustment)
                }
                previewButton("Reposition", systemImage: "move.3d") {
                    isAdjusting = false
                    _ = placement.apply(.removePlacement)
                    message = "Move your iPhone slowly to find a surface, then tap to preview your puzzle."
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.thinMaterial, in: Capsule())

            if isAdjusting {
                Button("Lock placement") {
                    isAdjusting = false
                    _ = placement.apply(.finishAdjustment)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Keep the current preview size and rotation")
            }
        }
    }

    private func previewButton(
        _ label: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(label, systemImage: systemImage)
                .font(.caption)
                .frame(minWidth: 78, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(label)
    }

    private var adjustmentGesture: some Gesture {
        SimultaneousGesture(
            MagnificationGesture().onChanged { value in
                transform = transform.changingScale(by: Float(value))
                _ = placement.apply(.updateTransform(transform))
            },
            RotationGesture().onChanged { value in
                transform = transform.changingYaw(by: Float(value.radians))
                _ = placement.apply(.updateTransform(transform))
            }
        )
    }
}

private struct ARPreviewFallback: View {
    let message: String
    let dismiss: DismissAction

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "arkit")
                .font(.system(size: 52))
            Text("AR Preview Unavailable")
                .font(.title2.bold())
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

private struct ARPreviewSessionView: UIViewRepresentable {
    let level: Level
    let placement: ARPlacementStateMachine
    let transform: ARBoardTransform
    let onSurfaceFound: (ARBoardTransform) -> Void
    let onPlacement: (ARBoardTransform) -> Void
    let onTrackingUpdate: (String, Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(
            frame: .zero,
            cameraMode: .ar,
            automaticallyConfigureSession: false
        )
        view.environment.background = .cameraFeed(exposureCompensation: 0)
        context.coordinator.attach(to: view)

        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        configuration.isLightEstimationEnabled = true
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
        view.session.delegate = nil
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        var parent: ARPreviewSessionView
        weak var view: ARView?
        var anchor: AnchorEntity?
        var board: Entity?

        init(_ parent: ARPreviewSessionView) {
            self.parent = parent
        }

        func attach(to view: ARView) {
            self.view = view
            view.session.delegate = self
            view.isOpaque = false
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            view.addGestureRecognizer(tap)
        }

        @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let view,
                  let result = view.raycast(
                    from: recognizer.location(in: view),
                    allowing: .estimatedPlane,
                    alignment: .horizontal
                  ).first else {
                parent.onTrackingUpdate("No horizontal surface found yet. Move slowly over a table or floor.", true)
                return
            }

            let point = SIMD3<Float>(
                result.worldTransform.columns.3.x,
                result.worldTransform.columns.3.y,
                result.worldTransform.columns.3.z
            )
            let camera = view.session.currentFrame?.camera.transform
            let yaw = Self.facingYaw(from: point, toward: camera)
            let proposed = ARBoardTransform(
                translation: point,
                yaw: yaw,
                scale: ARPreviewSizing.scale(for: parent.level)
            )

            if case .surfaceDetected = parent.placement.phase {
                parent.onPlacement(proposed)
            } else if !parent.placement.isPlaced {
                parent.onSurfaceFound(proposed)
            }
        }

        func updateContent() {
            guard parent.placement.isPlaced else {
                removeAnchor()
                return
            }

            if anchor == nil {
                let newAnchor = AnchorEntity(world: parent.transform.translation)
                let root = BoardRenderer.makeARPreviewBoard(from: parent.level)
                root.addChild(makeScaleReference(for: parent.level))
                let previewGame = GameState(level: parent.level)
                if let goal = previewGame.goal {
                    root.addChild(GoalFlag.make(for: goal, in: parent.level))
                }
                newAnchor.addChild(root)
                view?.scene.addAnchor(newAnchor)
                anchor = newAnchor
                board = root
            }

            guard let board else { return }
            board.transform.scale = SIMD3(repeating: parent.transform.scale)
            board.transform.rotation = simd_quatf(
                angle: parent.transform.yaw,
                axis: [0, 1, 0]
            )
            board.position = [
                0,
                ARPreviewSizing.restingOffset(
                    for: parent.level,
                    scale: parent.transform.scale
                ),
                0
            ]
        }

        private func makeScaleReference(for level: Level) -> Entity {
            let marker = ModelEntity(
                mesh: .generateSphere(radius: BoardRenderer.blockSize * 0.22),
                materials: [BoardRenderer.material(for: 3, in: level)]
            )
            marker.name = "ARPreviewScaleReference"
            marker.position = [0, -ARPreviewSizing.boardHeight(for: level) / 2, 0]
            return marker
        }

        private static func facingYaw(
            from point: SIMD3<Float>,
            toward cameraTransform: simd_float4x4?
        ) -> Float {
            guard let cameraTransform else { return 0 }
            let camera = SIMD3<Float>(
                cameraTransform.columns.3.x,
                cameraTransform.columns.3.y,
                cameraTransform.columns.3.z
            )
            let direction = SIMD2<Float>(camera.x - point.x, camera.z - point.z)
            guard simd_length(direction) > 0.001 else { return 0 }
            return atan2(direction.x, direction.y)
        }

        func removeAnchor() {
            anchor?.removeFromParent()
            anchor = nil
            board = nil
        }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            // Receipt of frames confirms the ARView is presenting the active
            // camera-backed session rather than a static virtual scene.
            _ = frame.timestamp
        }

        func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
            switch camera.trackingState {
            case .normal:
                parent.onTrackingUpdate("Tracking ready. Find a horizontal surface.", false)
            case .limited(let reason):
                parent.onTrackingUpdate(
                    "Tracking limited: \(String(describing: reason)). Move slowly and improve lighting.",
                    true
                )
            case .notAvailable:
                parent.onTrackingUpdate("AR tracking is unavailable.", true)
            }
        }

        func sessionWasInterrupted(_ session: ARSession) {
            parent.onTrackingUpdate(
                "AR session interrupted. The preview is preserved; resume when ready.",
                true
            )
        }

        func session(_ session: ARSession, didFailWithError error: Error) {
            parent.onTrackingUpdate(
                "AR session failed: \(error.localizedDescription)",
                true
            )
        }
    }
}
