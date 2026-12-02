import RealityKit
import UIKit

enum ManholeRenderer {
    static let layerName = "ManholeLayer"

    static func makeLayer(from level: Level) -> Entity {
        let layer = Entity()
        layer.name = layerName
        sync(layer, from: level)
        return layer
    }

    static func sync(in board: Entity, from level: Level) {
        guard let layer = board.findEntity(named: layerName) else { return }
        sync(layer, from: level)
    }

    static func position(for manhole: Manhole, in level: Level) -> SIMD3<Float>? {
        guard let cell = level.cell(x: manhole.column, y: manhole.row),
              cell.isOccupied else { return nil }
        let center = BoardRenderer.blockCenter(
            x: manhole.column, y: manhole.row, in: level
        )
        return [center.x,
                center.y + BoardRenderer.blockSize / 2 + 0.003,
                Float(cell.pullDepth) * BoardRenderer.depthStep]
    }

    static func isExposed(_ manhole: Manhole, in level: Level) -> Bool {
        guard let support = level.cell(x: manhole.column, y: manhole.row),
              support.isOccupied,
              support.pullDepth > 0 else { return false }
        guard manhole.row > 0,
              let above = level.cell(x: manhole.column, y: manhole.row - 1),
              above.isOccupied else { return true }
        return above.pullDepth < support.pullDepth
    }

    private static func sync(_ layer: Entity, from level: Level) {
        layer.children.forEach { $0.removeFromParent() }
        for manhole in level.manholes {
            guard let position = position(for: manhole, in: level) else { continue }
            let root = Entity()
            root.name = "Manhole_\(manhole.id.uuidString)"
            let color = color(for: manhole.colorIndex, in: level)

            let badge = BlockMechanicIndicator.makeManholeBadge(color: color)
            guard let support = level.cell(
                x: manhole.column, y: manhole.row
            ) else { continue }
            badge.position = BlockMechanicIndicator.frontPosition(
                column: manhole.column,
                row: manhole.row,
                pullDepth: support.pullDepth,
                in: level
            )
            root.addChild(badge)

            let openingRoot = Entity()
            openingRoot.name = "ManholeOpening"
            openingRoot.position = position
            let rim = ModelEntity(
                mesh: .generateCylinder(height: 0.006, radius: 0.034),
                materials: [SimpleMaterial(
                    color: color, roughness: 0.3, isMetallic: true
                )]
            )
            openingRoot.addChild(rim)
            let opening = ModelEntity(
                mesh: .generateCylinder(height: 0.007, radius: 0.025),
                materials: [UnlitMaterial(color: .black)]
            )
            opening.position.y = 0.004
            openingRoot.addChild(opening)
            if !isExposed(manhole, in: level) {
                let lid = ModelEntity(
                    mesh: .generateCylinder(height: 0.006, radius: 0.027),
                    materials: [SimpleMaterial(
                        color: color.withAlphaComponent(0.75),
                        roughness: 0.65, isMetallic: true
                    )]
                )
                lid.position.y = 0.008
                openingRoot.addChild(lid)
            }
            root.addChild(openingRoot)
            layer.addChild(root)
        }
    }

    private static func color(for index: UInt8, in level: Level) -> UIColor {
        let value = LevelColorPalette.color(at: index, in: level.palette)
        return UIColor(red: CGFloat(value.red) / 255, green: CGFloat(value.green) / 255, blue: CGFloat(value.blue) / 255, alpha: 1)
    }
}
