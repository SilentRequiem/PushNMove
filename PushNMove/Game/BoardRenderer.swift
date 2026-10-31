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

    static func makeBoard(from level: Level) -> Entity {

        let boardRoot = Entity()
        boardRoot.name = "BoardRoot"

        let spacing = blockSize + blockGap

        let totalWidth =
            Float(level.width - 1) * spacing

        let totalHeight =
            Float(level.height - 1) * spacing

        let mesh = MeshResource.generateBox(
            size: blockSize,
            cornerRadius: 0.008
        )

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
                    mesh: mesh,
                    materials: [material]
                )

                block.name = "Block_\(x)_\(y)"

                let xPosition =
                    Float(x) * spacing
                    - totalWidth / 2

                let yPosition =
                    totalHeight / 2
                    - Float(y) * spacing

                let zPosition =
                    Float(cell.pullDepth)
                    * depthStep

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