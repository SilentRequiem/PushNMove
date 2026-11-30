import RealityKit
import UIKit

/// Presentation-only wall behind the puzzle. It deliberately has no collision
/// component, so it cannot become a support surface or affect targeting.
enum BackboardRenderer {
    static let rootName = "PuzzleBackboard"
    static let panelName = "PuzzleBackboardPanel"
    static let frontZ: Float = -0.054
    static let thickness: Float = 0.028
    static let margin: Float = 0.055

    struct Dimensions: Equatable {
        let width: Float
        let height: Float
        let centerY: Float
        let centerZ: Float
    }

    static func dimensions(for level: Level) -> Dimensions {
        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        let width = Float(max(0, level.width - 1)) * spacing
            + BoardRenderer.blockSize + margin * 2
        let height = Float(max(0, level.height - 1)) * spacing
            + BoardRenderer.blockSize + margin * 2

        return Dimensions(
            width: width,
            height: height,
            centerY: 0,
            centerZ: frontZ - thickness / 2
        )
    }

    static func make(for level: Level) -> Entity {
        let root = Entity()
        root.name = rootName

        let size = dimensions(for: level)
        let panel = ModelEntity(
            mesh: .generateBox(
                size: [size.width, size.height, thickness],
                cornerRadius: 0.018
            ),
            materials: [
                SimpleMaterial(
                    color: UIColor(
                        red: 0.86,
                        green: 0.89,
                        blue: 0.84,
                        alpha: 1
                    ),
                    roughness: 0.94,
                    isMetallic: false
                )
            ]
        )
        panel.name = panelName
        panel.position = [0, size.centerY, size.centerZ]
        root.addChild(panel)

        addFrame(to: root, dimensions: size)
        return root
    }

    private static func addFrame(to root: Entity, dimensions: Dimensions) {
        let railWidth: Float = 0.018
        let railDepth: Float = 0.018
        let material = SimpleMaterial(
            color: UIColor(red: 0.65, green: 0.72, blue: 0.64, alpha: 1),
            roughness: 0.9,
            isMetallic: false
        )
        let horizontal = MeshResource.generateBox(
            size: [dimensions.width + railWidth, railWidth, railDepth],
            cornerRadius: railWidth / 3
        )
        let vertical = MeshResource.generateBox(
            size: [railWidth, dimensions.height + railWidth, railDepth],
            cornerRadius: railWidth / 3
        )
        let frameZ = frontZ - railDepth / 2 + 0.002

        for (name, mesh, position) in [
            ("BackboardTop", horizontal, SIMD3<Float>(0, dimensions.height / 2, frameZ)),
            ("BackboardBottom", horizontal, SIMD3<Float>(0, -dimensions.height / 2, frameZ)),
            ("BackboardLeft", vertical, SIMD3<Float>(-dimensions.width / 2, 0, frameZ)),
            ("BackboardRight", vertical, SIMD3<Float>(dimensions.width / 2, 0, frameZ))
        ] {
            let rail = ModelEntity(mesh: mesh, materials: [material])
            rail.name = name
            rail.position = position
            root.addChild(rail)
        }
    }
}
