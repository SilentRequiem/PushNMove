import RealityKit
import UIKit

enum ResetSwitchRenderer {
    static let layerName = "ResetSwitchLayer"
    private static let transitionDuration: TimeInterval = 0.18

    static func makeLayer(from level: Level, activeID: UUID? = nil) -> Entity {
        let layer = Entity()
        layer.name = layerName
        sync(layer, from: level, activeID: activeID)
        return layer
    }

    static func sync(in board: Entity, from level: Level, activeID: UUID? = nil) {
        guard let layer = board.findEntity(named: layerName) else { return }
        sync(layer, from: level, activeID: activeID)
    }

    static func position(for resetSwitch: ResetSwitch, in level: Level) -> SIMD3<Float> {
        var position = BoardRenderer.playerPosition(
            for: PlayerState(
                column: resetSwitch.column,
                depth: resetSwitch.depth,
                elevation: 0,
                facing: .up
            ),
            in: level
        )
        position.y -= BoardRenderer.blockSize * 0.31
        position.z -= BoardRenderer.blockSize * 0.10
        return position
    }

    private static func sync(_ layer: Entity, from level: Level, activeID: UUID?) {
        let previousRoots = layer.children.reduce(into: [String: Entity]()) {
            $0[$1.name] = $1
        }
        layer.children.forEach { $0.removeFromParent() }

        for resetSwitch in level.resetSwitches {
            let root = Entity()
            root.name = "ResetSwitch_\(resetSwitch.id.uuidString)"
            let oldRoot = previousRoots[root.name]
            let position = position(for: resetSwitch, in: level)

            let base = ModelEntity(
                mesh: .generateBox(size: [0.070, 0.010, 0.070], cornerRadius: 0.012),
                materials: [SimpleMaterial(
                    color: UIColor(white: 0.15, alpha: 1),
                    roughness: 0.55,
                    isMetallic: true
                )]
            )
            base.name = "ResetSwitchBase"
            base.position = position
            root.addChild(base)

            let button = ModelEntity(
                mesh: .generateCylinder(height: 0.014, radius: 0.026),
                materials: [SimpleMaterial(
                    color: .systemOrange,
                    roughness: 0.35,
                    isMetallic: false
                )]
            )
            button.name = "ResetSwitchButton"
            button.position = position
            button.position.y += activeID == resetSwitch.id ? 0.007 : 0.014
            button.scale = activeID == resetSwitch.id ? [1.12, 0.55, 1.12] : .one
            root.addChild(button)

            // Four inward bars distinguish reset from the colored extension switch.
            for offset in [-0.014 as Float, 0.014] {
                let bar = ModelEntity(
                    mesh: .generateBox(size: [0.022, 0.004, 0.006]),
                    materials: [UnlitMaterial(color: .white)]
                )
                bar.name = offset < 0 ? "ResetSwitchSymbolLeft" : "ResetSwitchSymbolRight"
                bar.position = button.position + [offset, 0.009, 0]
                root.addChild(bar)
            }

            layer.addChild(root)
            animate(base, from: oldRoot?.findEntity(named: base.name), to: base.transform, in: root)
            animate(button, from: oldRoot?.findEntity(named: button.name), to: button.transform, in: root)
        }
    }

    private static func animate(
        _ entity: Entity,
        from previous: Entity?,
        to transform: Transform,
        in parent: Entity
    ) {
        guard let previous, previous.transform != transform else { return }
        entity.transform = previous.transform
        entity.move(
            to: transform,
            relativeTo: parent,
            duration: transitionDuration,
            timingFunction: .easeInOut
        )
    }
}
