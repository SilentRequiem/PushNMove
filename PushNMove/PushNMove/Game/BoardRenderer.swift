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

        // The garden is visual scenery only. Keep the puzzle's original
        // collision and level geometry completely separate.
        boardRoot.addChild(StageEnvironment.make(for: level))
        boardRoot.addChild(StageLighting.make())
        boardRoot.addChild(BackboardRenderer.make(for: level))

        boardRoot.addChild(
            GroupRenderer.makeLayer(from: level)
        )
        boardRoot.addChild(ManholeRenderer.makeLayer(from: level))
        boardRoot.addChild(PulloutSwitchRenderer.makeLayer(from: level))
        boardRoot.addChild(ResetSwitchRenderer.makeLayer(from: level))

        return boardRoot
    }

    /// A camera-feed-safe presentation of a puzzle. The normal board retains
    /// its garden and lighting; AR preview deliberately contains only puzzle
    /// geometry and authored gadget markers.
    static func makeARPreviewBoard(from level: Level) -> Entity {
        let boardRoot = Entity()
        boardRoot.name = "ARPreviewBoardRoot"
        boardRoot.addChild(BackboardRenderer.make(for: level))
        boardRoot.addChild(GroupRenderer.makeLayer(from: level))
        boardRoot.addChild(ManholeRenderer.makeLayer(from: level))
        boardRoot.addChild(PulloutSwitchRenderer.makeLayer(from: level))
        boardRoot.addChild(ResetSwitchRenderer.makeLayer(from: level))
        return boardRoot
    }


    static func material(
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

    static func material(for colorIndex: UInt8, in level: Level) -> SimpleMaterial {
        let color = LevelColorPalette.color(at: colorIndex, in: level.palette)
        return SimpleMaterial(
            color: UIColor(red: CGFloat(color.red) / 255, green: CGFloat(color.green) / 255, blue: CGFloat(color.blue) / 255, alpha: 1),
            roughness: 0.75,
            isMetallic: false
        )
    }
}

extension BoardRenderer {

    /// Converts the player's grid position into a 3D position.
    nonisolated static func playerPosition(
        for player: PlayerState,
        in level: Level
    ) -> SIMD3<Float> {

        let spacing = blockSize + blockGap
        let totalWidth = Float(level.width - 1) * spacing
        let totalHeight = Float(level.height - 1) * spacing

        let x = player.preciseColumn * spacing
            - totalWidth / 2

        // Place the player's feet below the bottom wall row.
        let floorY = -totalHeight / 2 - blockSize / 2
        let radius = blockSize * 0.34
        let y = floorY + radius
            + Float(player.elevation) * spacing

        // Positive Z moves outward, toward the camera.
        let z = player.preciseDepth * depthStep
            + blockSize * 0.6

        return SIMD3<Float>(x, y, z)
    }

    static func gridPosition(
        for worldPosition: SIMD3<Float>,
        in level: Level
    ) -> SIMD2<Float> {
        let spacing = blockSize + blockGap
        let totalWidth = Float(level.width - 1) * spacing
        return SIMD2<Float>(
            (worldPosition.x + totalWidth / 2) / spacing,
            worldPosition.z / depthStep
        )
    }
    
    
    /// Finds the center of a wall cell in RealityKit coordinates.
    static func blockCenter(
        x: Int,
        y: Int,
        in level: Level
    ) -> SIMD2<Float> {
        let spacing = blockSize + blockGap

        return SIMD2<Float>(
            Float(x) * spacing
                - Float(level.width - 1) * spacing / 2,
            Float(level.height - 1) * spacing / 2
                - Float(y) * spacing
        )
    }

}



 
