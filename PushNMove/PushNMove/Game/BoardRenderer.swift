//
//  BoardRenderer.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import RealityKit
import UIKit

enum BoardRenderer {

    static let blockSize: Float = 0.10
    static let blockGap: Float = 0.006
    static let depthStep: Float = 0.10
    
    
    /// A pulled block grows outward from the wall.
    static func mesh(for depth: UInt8) -> MeshResource {
        let length = blockSize + Float(depth) * depthStep

        return MeshResource.generateBox(
            size: SIMD3<Float>(
                blockSize,
                blockSize,
                length
            ),
            cornerRadius: 0.008
        )
    }

    /// Keeps the back of the block against the wall.
    static func centerZ(for depth: UInt8) -> Float {
        Float(depth) * depthStep / 2
    }

    /// Returns the front surface of an extended block.
    static func frontZ(for depth: UInt8) -> Float {
        blockSize / 2 + Float(depth) * depthStep
    }


    static func makeBoard(from level: Level) -> Entity {

        let boardRoot = Entity()
        boardRoot.name = "BoardRoot"

        let spacing = blockSize + blockGap

        let totalWidth =
            Float(level.width - 1) * spacing

        let totalHeight =
            Float(level.height - 1) * spacing

        for y in 0..<level.height {
            for x in 0..<level.width {

                guard let cell = level.cell(x: x, y: y),
                      cell.isOccupied else {
                    continue
                }

                let material = material(
                    for: cell.colorIndex
                )

                let block = ModelEntity(
                    mesh: Self.mesh(for: cell.pullDepth),
                    materials: [material]
                )

                block.name = "Block_\(x)_\(y)"

                let xPosition =
                    Float(x) * spacing
                    - totalWidth / 2

                let yPosition =
                    totalHeight / 2
                    - Float(y) * spacing

                let zPosition = Self.centerZ(
                    for: cell.pullDepth
                )

                block.position = [
                    xPosition,
                    yPosition,
                    zPosition
                ]

                boardRoot.addChild(block)
            }
        }

        return boardRoot
    }

    private static func material(
        for colorIndex: UInt8
    ) -> SimpleMaterial {

        let color: UIColor

        switch colorIndex {
        case 1:
            color = .systemRed

        case 2:
            color = .systemBlue

        case 3:
            color = .systemGreen

        case 4:
            color = .systemYellow

        default:
            color = .systemGray
        }

        return SimpleMaterial(
            color: color,
            roughness: 0.75,
            isMetallic: false
        )
    }
}

extension BoardRenderer {

    /// Converts the player's grid position into a 3D position.
    static func playerPosition(
        for player: PlayerState,
        in level: Level
    ) -> SIMD3<Float> {

        let spacing = blockSize + blockGap
        let totalWidth = Float(level.width - 1) * spacing
        let totalHeight = Float(level.height - 1) * spacing

        let x = Float(player.column) * spacing
            - totalWidth / 2

        // Place the player's feet below the bottom wall row.
        let floorY = -totalHeight / 2 - blockSize / 2
        let radius = blockSize * 0.34
        let y = floorY + radius
            + Float(player.elevation) * spacing

        // Positive Z moves outward, toward the camera.
        let z = Float(player.depth) * depthStep
            + blockSize * 0.6

        return SIMD3<Float>(x, y, z)
    }
}

 
