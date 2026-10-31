//
//  ContentView.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//

import SwiftUI
import RealityKit

struct ContentView: View {

    @State private var gameState = GameState()

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            RealityView { content in
                content.camera = .virtual

                // Create the wall once from the level grid.
                let board = BoardRenderer.makeBoard(
                    from: gameState.level
                )

                // A white marker identifies the selected block.
                let marker = ModelEntity(
                    mesh: .generateSphere(radius: 0.014),
                    materials: [
                        SimpleMaterial(
                            color: .white,
                            roughness: 0.4,
                            isMetallic: false
                        )
                    ]
                )

                marker.name = "SelectionMarker"

                if let block = board.findEntity(
                    named: "Block_2_2"
                ) {
                    marker.position = block.position
                        + SIMD3<Float>(
                            0,
                            0,
                            BoardRenderer.blockSize * 0.7
                        )
                }

                board.addChild(marker)
                content.add(board)

                // The slight angle makes pulled blocks easier to see.
                let camera = PerspectiveCamera()
                camera.look(
                    at: .zero,
                    from: [0.18, 0.14, 1.4],
                    relativeTo: nil
                )
                content.add(camera)

            } update: { content in
                let x = gameState.selectedX
                let y = gameState.selectedY
                let depth = gameState.selectedPullDepth

                guard let board = content.entities.first(
                    where: { $0.name == "BoardRoot" }
                ),
                let block = board.findEntity(
                    named: "Block_\(x)_\(y)"
                ) else {
                    return
                }

                // The grid decides the depth.
                // RealityKit only displays the new position.
                block.position.z =
                    Float(depth) * BoardRenderer.depthStep

                // Keep the marker in front of the selected block.
                if let marker = board.findEntity(
                    named: "SelectionMarker"
                ) {
                    marker.position = block.position
                        + SIMD3<Float>(
                            0,
                            0,
                            BoardRenderer.blockSize * 0.7
                        )
                }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Text("Push N' Move")
                        .font(.headline)

                    Spacer()

                    Text(
                        "Test target: Column \(gameState.selectedX + 1), Row \(gameState.selectedY + 1)"
                    )
                    .font(.subheadline)
                }
                .foregroundStyle(.white)
                .padding(.top, 12)

                Spacer()

                HStack(alignment: .bottom) {
                    HStack(spacing: 12) {
                        Button("Push") {
                            gameState.handle(.push)
                        }
                        .disabled(gameState.selectedPullDepth == 0)

                        Text(
                            "Depth \(gameState.selectedPullDepth) / 3"
                        )
                        .font(.headline)
                        .foregroundStyle(.white)
                        .monospacedDigit()

                        Button("Pull") {
                            gameState.handle(.pull)
                        }
                        .disabled(
                            gameState.selectedPullDepth
                            == GameState.maxPullDepth
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(12)
                    .background(
                        .black.opacity(0.8),
                        in: RoundedRectangle(cornerRadius: 14)
                    )

                    Spacer()

                    // Temporary directional controls for target selection.
                    VStack(spacing: 4) {
                        selectionButton(
                            .up,
                            symbol: "arrow.up",
                            label: "Select above"
                        )

                        HStack(spacing: 4) {
                            selectionButton(
                                .left,
                                symbol: "arrow.left",
                                label: "Select left"
                            )

                            selectionButton(
                                .down,
                                symbol: "arrow.down",
                                label: "Select below"
                            )

                            selectionButton(
                                .right,
                                symbol: "arrow.right",
                                label: "Select right"
                            )
                        }
                    }
                }
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
        }
    }

    /// Sends a directional selection change to GameState.
    private func selectionButton(
        _ direction: GridDirection,
        symbol: String,
        label: String
    ) -> some View {
        Button {
            gameState.debugSelect(direction)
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
