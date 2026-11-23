import RealityKit
import UIKit

/// An original bright toy-garden stage built entirely from simple geometry.
/// None of these objects participate in movement, footing, or block collision.
enum StageEnvironment {
    static let rootName = "GardenStage"

    struct Dimensions: Equatable {
        let boardWidth: Float
        let boardHeight: Float
        let platformWidth: Float
        let platformDepth: Float
        let floorY: Float
        let backdropWidth: Float
        let backdropHeight: Float
    }

    static func dimensions(for level: Level) -> Dimensions {
        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        let width = Float(level.width - 1) * spacing + BoardRenderer.blockSize
        let height = Float(level.height - 1) * spacing + BoardRenderer.blockSize
        let platformWidth = max(1.50, width + 0.75)
        let platformDepth: Float = 1.35
        let floorY = -Float(level.height - 1) * spacing / 2
            - BoardRenderer.blockSize / 2

        return Dimensions(
            boardWidth: width,
            boardHeight: height,
            platformWidth: platformWidth,
            platformDepth: platformDepth,
            floorY: floorY,
            backdropWidth: max(6.0, width * 3.0),
            backdropHeight: max(4.0, height * 2.8)
        )
    }

    static func make(for level: Level) -> Entity {
        let root = Entity()
        root.name = rootName
        let d = dimensions(for: level)

        func unlit(
            _ name: String,
            size: SIMD3<Float>,
            at position: SIMD3<Float>,
            color: UIColor
        ) {
            let piece = ModelEntity(
                mesh: .generateBox(size: size),
                materials: [UnlitMaterial(color: color)]
            )
            piece.name = name
            piece.position = position
            root.addChild(piece)
        }

        func softBox(
            _ name: String,
            size: SIMD3<Float>,
            at position: SIMD3<Float>,
            color: UIColor,
            corner: Float = 0.03
        ) {
            let piece = ModelEntity(
                mesh: .generateBox(
                    size: size,
                    cornerRadius: min(corner, min(size.x, min(size.y, size.z)) * 0.48)
                ),
                materials: [
                    SimpleMaterial(
                        color: color,
                        roughness: 0.92,
                        isMetallic: false
                    )
                ]
            )
            piece.name = name
            piece.position = position
            root.addChild(piece)
        }

        func bubble(
            _ name: String,
            position: SIMD3<Float>,
            radii: SIMD3<Float>,
            color: UIColor
        ) {
            let piece = ModelEntity(
                mesh: .generateSphere(radius: 1),
                materials: [UnlitMaterial(color: color)]
            )
            piece.name = name
            piece.position = position
            piece.scale = radii
            root.addChild(piece)
        }

        let blueSky = UIColor(
            red: 0.53, green: 0.84, blue: 0.98, alpha: 1
        )
        let distantGreen = UIColor(
            red: 0.55, green: 0.77, blue: 0.62, alpha: 1
        )
        let mintHill = UIColor(
            red: 0.39, green: 0.70, blue: 0.54, alpha: 1
        )
        let brightGrass = UIColor(
            red: 0.52, green: 0.82, blue: 0.39, alpha: 1
        )
        let dirt = UIColor(
            red: 0.75, green: 0.54, blue: 0.35, alpha: 1
        )

        // The backdrop stays well behind every possible pull depth.
        // It is oversized enough to fill angled perspectives as well.
        unlit(
            "ClearBlueSky",
            size: [d.backdropWidth, d.backdropHeight, 0.01],
            at: [0, 0, -1.9],
            color: blueSky
        )

        // Rounded distant hills and a warm sun give the scene some depth.
        let hillY = -max(0.50, d.boardHeight * 0.43)
        bubble(
            "FarLeftHill",
            position: [-d.backdropWidth * 0.24, hillY, -1.72],
            radii: [d.backdropWidth * 0.32, 0.49, 0.055],
            color: distantGreen
        )
        bubble(
            "FarRightHill",
            position: [d.backdropWidth * 0.25, hillY - 0.1, -1.68],
            radii: [d.backdropWidth * 0.37, 0.56, 0.065],
            color: mintHill
        )
        bubble(
            "WarmSun",
            position: [d.backdropWidth * 0.27, d.backdropHeight * 0.27, -1.63],
            radii: [0.21, 0.21, 0.025],
            color: UIColor(red: 1.0, green: 0.88, blue: 0.47, alpha: 1)
        )

        func cloud(at x: Float, y: Float, index: Int, scale: Float) {
            let puffs: [(Float, Float, Float, Float)] = [
                (-0.12, 0, 0.15, 0.085),
                (0, 0.04, 0.18, 0.11),
                (0.14, 0, 0.16, 0.088)
            ]

            for (i, puff) in puffs.enumerated() {
                bubble(
                    "Cloud_\(index)_\(i)",
                    position: [
                        x + puff.0 * scale,
                        y + puff.1 * scale,
                        -1.61
                    ],
                    radii: [
                        puff.2 * scale,
                        puff.3 * scale,
                        0.025
                    ],
                    color: .white
                )
            }
        }

        cloud(
            at: -d.backdropWidth * 0.30,
            y: d.backdropHeight * 0.27,
            index: 1,
            scale: 1.2
        )
        cloud(
            at: d.backdropWidth * 0.05,
            y: d.backdropHeight * 0.38,
            index: 2,
            scale: 0.82
        )

        // A grass-topped toy platform supports the visual stage. It is
        // slightly below the gameplay floor so it cannot hide a character.
        softBox(
            "GrassIsland",
            size: [d.platformWidth, 0.16, d.platformDepth],
            at: [0, d.floorY - 0.085, 0.15],
            color: dirt,
            corner: 0.05
        )
        softBox(
            "GrassTop",
            size: [d.platformWidth + 0.035, 0.035, d.platformDepth + 0.035],
            at: [0, d.floorY - 0.022, 0.15],
            color: brightGrass,
            corner: 0.013
        )

        // Little side decorations frame the board without covering it.
        let sideX = d.boardWidth / 2 + 0.21
        for sign in [Float(-1), Float(1)] {
            let trunkX = sign * sideX

            softBox(
                sign < 0 ? "LeftTreeTrunk" : "RightTreeTrunk",
                size: [0.055, 0.22, 0.055],
                at: [trunkX, d.floorY + 0.10, -0.40],
                color: dirt,
                corner: 0.014
            )
            bubble(
                sign < 0 ? "LeftTreeCrown" : "RightTreeCrown",
                position: [trunkX, d.floorY + 0.29, -0.40],
                radii: [0.16, 0.17, 0.13],
                color: UIColor(
                    red: 0.28, green: 0.67, blue: 0.39, alpha: 1
                )
            )
        }

        return root
    }
}
