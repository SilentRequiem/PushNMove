import RealityKit
import UIKit

/// Procedural front-face badges shared by block-mounted mechanics. The badge
/// has no collision component, so it never changes targeting or movement.
enum BlockMechanicIndicator {
    static let rootName = "BlockMechanicIndicator"
    static let plateName = "MechanicIndicatorPlate"
    static let symbolName = "MechanicIndicatorSymbol"

    static func frontPosition(
        column: Int,
        row: Int,
        pullDepth: UInt8,
        in level: Level
    ) -> SIMD3<Float> {
        let center = BoardRenderer.blockCenter(x: column, y: row, in: level)
        return [
            center.x,
            center.y,
            BoardRenderer.frontZ(for: pullDepth) + 0.006
        ]
    }

    static func makeManholeBadge(color: UIColor) -> Entity {
        let root = Entity()
        root.name = rootName

        let plate = ModelEntity(
            mesh: .generateBox(
                size: [0.052, 0.052, 0.004],
                cornerRadius: 0.009
            ),
            materials: [SimpleMaterial(
                color: UIColor(white: 0.12, alpha: 0.92),
                roughness: 0.72,
                isMetallic: false
            )]
        )
        plate.name = plateName
        root.addChild(plate)

        // Flattened concentric discs read as a portal from every camera mode.
        let outer = ModelEntity(
            mesh: .generateCylinder(height: 0.005, radius: 0.018),
            materials: [UnlitMaterial(color: color)]
        )
        outer.name = symbolName
        outer.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        outer.position.z = 0.005
        root.addChild(outer)

        let center = ModelEntity(
            mesh: .generateCylinder(height: 0.006, radius: 0.010),
            materials: [UnlitMaterial(color: .black)]
        )
        center.name = "ManholeIndicatorOpening"
        center.orientation = outer.orientation
        center.position.z = 0.009
        root.addChild(center)
        return root
    }

    static func makePulloutSwitchBadge(color: UIColor) -> Entity {
        let root = Entity()
        root.name = rootName

        let plate = ModelEntity(
            mesh: .generateBox(
                size: [0.052, 0.052, 0.004],
                cornerRadius: 0.009
            ),
            materials: [SimpleMaterial(
                color: UIColor(white: 0.12, alpha: 0.92),
                roughness: 0.72,
                isMetallic: false
            )]
        )
        plate.name = plateName
        root.addChild(plate)

        // Three outward chevrons communicate that the matching color extends.
        for index in 0..<3 {
            let bar = ModelEntity(
                mesh: .generateBox(size: [0.028, 0.006, 0.004]),
                materials: [UnlitMaterial(color: color)]
            )
            bar.name = index == 0 ? symbolName : "PulloutIndicatorBar"
            bar.position = [0, Float(index - 1) * 0.012, 0.006]
            root.addChild(bar)
        }
        return root
    }
}
