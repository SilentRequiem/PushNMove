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

    
    @State private var gameState = GameState.firstPlayableLevel()

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            RealityView { content in
                content.camera = .virtual

                // Create the board from the level data.
                let board = BoardRenderer.makeBoard(
                    from: gameState.level
                )

                // Orange sphere used until we make a character.
                let player = ModelEntity(
                    mesh: .generateSphere(
                        radius: BoardRenderer.blockSize * 0.34
                    ),
                    materials: [
                        SimpleMaterial(
                            color: .systemOrange,
                            roughness: 0.7,
                            isMetallic: false
                        )
                    ]
                )

                player.name = "PlayerMarker"
                player.position = BoardRenderer.playerPosition(
                    for: gameState.player,
                    in: gameState.level
                )
                board.addChild(player)

                // Shows which block can currently be grabbed.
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
                
                
                
                // Show a green marker where the player must finish.
                if let goal = gameState.goal {
                    let goalMarker = ModelEntity(
                        mesh: .generateSphere(
                            radius: BoardRenderer.blockSize * 0.22
                        ),
                        materials: [
                            SimpleMaterial(
                                color: .systemMint,
                                roughness: 0.25,
                                isMetallic: false
                            )
                        ]
                    )

                    goalMarker.name = "GoalMarker"

                    let goalPosition = PlayerState(
                        column: goal.column,
                        depth: goal.depth,
                        elevation: goal.elevation,
                        facing: .up
                    )

                    goalMarker.position = BoardRenderer.playerPosition(
                        for: goalPosition,
                        in: gameState.level
                    ) + SIMD3<Float>(0, 0.045, 0)

                    board.addChild(goalMarker)
                }

                
                content.add(board)

                // Move the camera closer for landscape gameplay.
                let camera = PerspectiveCamera()
                camera.look(
                    at: [0, -0.05, 0.05],
                    from: [0.22, 0.15, 1.05],
                    relativeTo: nil
                )
                content.add(camera)

            } update: { content in

                let level = gameState.level
                let playerState = gameState.player
                let target = gameState.targetBlock

                guard let board = content.entities.first(
                    where: { $0.name == "BoardRoot" }
                ) else {
                    return
                }

                // Refresh existing block positions from the grid.
                for y in 0..<level.height {
                    for x in 0..<level.width {
                        guard let cell = level.cell(x: x, y: y),
                              let block = board.findEntity(
                                named: "Block_\(x)_\(y)"
                              ) else {
                            continue
                        }

                        
                        // Update the mesh only when the block depth changes.
                        let newZ = BoardRenderer.centerZ(
                            for: cell.pullDepth
                        )

                        if abs(block.position.z - newZ) > 0.0001 {
                            if var model = block.components[ModelComponent.self] {
                                model.mesh = BoardRenderer.mesh(
                                    for: cell.pullDepth
                                )
                                block.components.set(model)
                            }

                            block.position.z = newZ
                        }

                    }
                }

                // The player moves according to GameState.
                if let player = board.findEntity(
                    named: "PlayerMarker"
                ) {
                    player.position = BoardRenderer.playerPosition(
                        for: playerState,
                        in: level
                    )
                }

                // Show the surface the player can grab.
                if let marker = board.findEntity(
                    named: "TargetMarker"
                ) {
                    if let target,
                       let block = board.findEntity(
                        named: "Block_\(target.x)_\(target.y)"
                       ),
                       let cell = level.cell(
                        x: target.x,
                        y: target.y
                       ) {

                        marker.isEnabled = true

                        let sideOffset =
                            BoardRenderer.blockSize / 2 + 0.018

                        switch playerState.facing {
                        case .up:
                            marker.position = SIMD3<Float>(
                                block.position.x,
                                block.position.y,
                                BoardRenderer.frontZ(
                                    for: cell.pullDepth
                                ) + 0.018
                            )

                        case .left:
                            marker.position = SIMD3<Float>(
                                block.position.x + sideOffset,
                                block.position.y,
                                Float(playerState.depth)
                                    * BoardRenderer.depthStep
                            )

                        case .right:
                            marker.position = SIMD3<Float>(
                                block.position.x - sideOffset,
                                block.position.y,
                                Float(playerState.depth)
                                    * BoardRenderer.depthStep
                            )

                        case .down:
                            marker.isEnabled = false
                        }
                    } else {
                        marker.isEnabled = false
                    }
                }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Text("Push N' Move")
                        .font(.headline)

                    Spacer()

                    Text(
                        "Column \(gameState.player.column + 1) | Depth \(gameState.player.depth) | Height \(gameState.player.elevation) | \(gameState.facingLabel)"
                    )
                    .font(.subheadline)
                }
                .foregroundStyle(.white)
                .padding(.top, 12)

                Spacer()

                HStack(alignment: .bottom, spacing: 16) {

                    VStack(alignment: .leading, spacing: 10) {
                        Text(gameState.statusText)
                            .font(.caption)
                            .foregroundStyle(.white)

                        
                        Text(
                            gameState.targetPullDepth.map {
                                "Target: \(gameState.targetGroupCount) blocks | Depth: \($0) / 3"
                            } ?? "No block in reach"
                        )
                        .font(.caption)
                        .foregroundStyle(.white)

                        
                        Text("History: \(gameState.historyCount) actions")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.75))

                        HStack(spacing: 12) {
                            Button("Push") {
                                gameState.handle(.push)
                            }
                            .disabled(!gameState.canPush)

                            Button("Pull") {
                                gameState.handle(.pull)
                            }
                            .disabled(!gameState.canPull)
                            
                            Button("Undo") {
                                gameState.handle(.undo)
                            }
                            .disabled(!gameState.canUndo)

                            Button("Reset") {
                                gameState.handle(.reset)
                            }

                            Button("Jump") {
                                gameState.handle(.jump)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(12)
                    .background(
                        .black.opacity(0.8),
                        in: RoundedRectangle(cornerRadius: 14)
                    )

                    Spacer(minLength: 12)

                    // These are temporary visible movement controls.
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
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
        }
        
        
        Text("Training 01: Reach the green goal")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.85))

        if gameState.isComplete {
            Text("LEVEL COMPLETE!")
                .font(.title2.bold())
                .foregroundStyle(.green)
                .padding(12)
                .background(
                    .black.opacity(0.85),
                    in: RoundedRectangle(cornerRadius: 12)
                )
        }

        
    }

    /// Sends a movement direction through PlayerAction.
    private func moveButton(
        _ direction: GridDirection,
        symbol: String,
        label: String
    ) -> some View {
        Button {
            gameState.handle(.move(direction))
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
