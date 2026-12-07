import SwiftUI
import RealityKit
import ARKit
import UIKit

/// Minimal camera/session diagnostic. It intentionally does not use the puzzle
/// renderer or any normal gameplay scene hierarchy.
struct ARDiagnosticView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var diagnosticStatus = "Waiting for ARSession camera frames…"

    var body: some View {
        ZStack {
            if !ARCapability.isSupported {
                diagnosticMessage("AR world tracking is unavailable on this device or in the Simulator.")
            } else if ARCapability.cameraPermissionDenied {
                diagnosticMessage(ARCapability.cameraPermissionMessage)
            } else {
                ARDiagnosticSessionView { status in
                    diagnosticStatus = status
                }
                    .ignoresSafeArea()
            }

            VStack(spacing: 8) {
                HStack {
                    Label("AR Camera Diagnostic", systemImage: "camera.viewfinder")
                        .font(.headline)
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                Spacer()

                VStack(spacing: 4) {
                    Text(diagnosticStatus)
                        .font(.caption.monospaced())
                    Text("Tap a detected horizontal surface to place one diagnostic cube.")
                }
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 10)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func diagnosticMessage(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.slash")
                .font(.system(size: 46))
            Text("AR Diagnostic Unavailable")
                .font(.title2.bold())
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

private struct ARDiagnosticSessionView: UIViewRepresentable {
    let onStatus: (String) -> Void

    init(onStatus: @escaping (String) -> Void) {
        self.onStatus = onStatus
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onStatus: onStatus)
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
        view.session.delegate = context.coordinator
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {}

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        view.session.pause()
        view.session.delegate = nil
        coordinator.removeCube()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        let onStatus: (String) -> Void
        private weak var view: ARView?
        private var cubeAnchor: AnchorEntity?
        private var frameCount = 0
        private var lastCameraImageSize = "not available"

        init(onStatus: @escaping (String) -> Void) {
            self.onStatus = onStatus
        }

        func attach(to view: ARView) {
            self.view = view
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(placeCube(_:)))
            view.addGestureRecognizer(recognizer)
        }

        @objc private func placeCube(_ recognizer: UITapGestureRecognizer) {
            guard let view else { return }
            let point = recognizer.location(in: view)
            guard let result = view.raycast(
                from: point,
                allowing: .estimatedPlane,
                alignment: .horizontal
            ).first else { return }

            removeCube()
            let anchor = AnchorEntity(world: result.worldTransform)
            let cube = ModelEntity(
                mesh: .generateBox(size: 0.08),
                materials: [SimpleMaterial(color: .systemBlue, isMetallic: false)]
            )
            cube.position.y = 0.04
            anchor.addChild(cube)
            view.scene.addAnchor(anchor)
            cubeAnchor = anchor
        }

        func removeCube() {
            cubeAnchor?.removeFromParent()
            cubeAnchor = nil
        }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            frameCount += 1
            let image = frame.capturedImage
            let width = CVPixelBufferGetWidth(image)
            let height = CVPixelBufferGetHeight(image)
            lastCameraImageSize = "\(width)×\(height)"

            guard frameCount == 1 || frameCount.isMultiple(of: 15) else { return }
            let currentFrameStatus = session.currentFrame == nil ? "nil" : "available"
            let status = "Frames: \(frameCount) · capturedImage: \(lastCameraImageSize) · currentFrame: \(currentFrameStatus)"
            DispatchQueue.main.async { [onStatus] in
                onStatus(status)
            }

            // Keep diagnostics textual only. The camera image is inspected for
            // dimensions and is never logged, retained, or copied.
            _ = frameCount
            _ = lastCameraImageSize
        }
    }
}
