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

                // Use a normal game camera instead of AR.
                content.camera = .virtual

                // Build the wall from our saved grid values.
                let board = BoardRenderer.makeBoard(
                    from: gameState.level
                )

                content.add(board)

                let camera = PerspectiveCamera()

                // A slight angle makes the block depth easier to see.
                camera.look(
                    at: .zero,
                    from: [0.18, 0.14, 1.4],
                    relativeTo: nil
                )

                content.add(camera)

            } update: { content in

                // Read the latest depth after a button press.
                let depth = gameState.centerPullDepth

                guard let board = content.entities.first(
                    where: { $0.name == "BoardRoot" }
                ),
                let block = board.findEntity(
                    named: "Block_2_2"
                ) else {
                    return
                }

                // Move only the changed block toward or away
                // from the camera. Do not rebuild the wall.
                block.position.z =
                    Float(depth) * BoardRenderer.depthStep
            }
            .ignoresSafeArea()

            VStack {

                Text("Push N' Move")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.top, 12)

                Spacer()

                HStack(spacing: 16) {

                    Button("Push") {
                        gameState.handle(.push)
                    }
                    .disabled(gameState.centerPullDepth == 0)

                    Text(
                        "Depth: \(gameState.centerPullDepth) / 3"
                    )
                    .font(.headline)
                    .foregroundStyle(.white)
                    .monospacedDigit()

                    Button("Pull") {
                        gameState.handle(.pull)
                    }
                    .disabled(
                        gameState.centerPullDepth ==
                        GameState.maxPullDepth
                    )
                }
                .buttonStyle(.borderedProminent)
                .padding(16)
                .background(
                    .black.opacity(0.75),
                    in: RoundedRectangle(cornerRadius: 16)
                )
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 16)
        }
    }
}

#Preview {
    ContentView()
}
