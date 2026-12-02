import RealityKit
import UIKit

enum PulloutSwitchRenderer {
    static let layerName = "PulloutSwitchLayer"
    private static let transitionDuration: TimeInterval = 0.18

    static func makeLayer(from level: Level) -> Entity {
        let layer = Entity()
        layer.name = layerName
        sync(layer, from: level, activeID: nil)
        return layer
    }

    static func sync(
        in board: Entity,
        from level: Level,
        activeID: UUID? = nil
    ) {
        guard let layer = board.findEntity(named: layerName) else { return }
        sync(layer, from: level, activeID: activeID)
    }

    static func position(
        for pulloutSwitch: PulloutSwitch,
        in level: Level
    ) -> SIMD3<Float>? {
        guard let support = level.cell(
            x: pulloutSwitch.column, y: pulloutSwitch.row
        ), support.isOccupied else { return nil }
        let center = BoardRenderer.blockCenter(
            x: pulloutSwitch.column, y: pulloutSwitch.row, in: level
        )
        return [
            center.x,
            center.y + BoardRenderer.blockSize / 2 + 0.004,
            Float(support.pullDepth) * BoardRenderer.depthStep
        ]
    }

    static func isExposed(
        _ pulloutSwitch: PulloutSwitch,
        in level: Level
    ) -> Bool {
        guard let support = level.cell(
            x: pulloutSwitch.column, y: pulloutSwitch.row
        ), support.isOccupied, support.pullDepth > 0 else { return false }
        guard pulloutSwitch.row > 0,
              let above = level.cell(
                x: pulloutSwitch.column, y: pulloutSwitch.row - 1
              ), above.isOccupied else { return true }
        return above.pullDepth < support.pullDepth
    }

    static func color(for index: UInt8, in level: Level) -> UIColor {
        let value = LevelColorPalette.color(at: index, in: level.palette)
        return UIColor(red: CGFloat(value.red) / 255, green: CGFloat(value.green) / 255, blue: CGFloat(value.blue) / 255, alpha: 1)
    }

    private static func sync(
        _ layer: Entity,
        from level: Level,
        activeID: UUID?
    ) {
        // RealityKit can retain an outgoing animated entity for one update.
        // Prefer the newest matching root instead of assuming names are unique.
        let previousRoots = layer.children.reduce(into: [String: Entity]()) {
            $0[$1.name] = $1
        }
        layer.children.forEach { $0.removeFromParent() }
        for pulloutSwitch in level.pulloutSwitches {
            guard let position = position(for: pulloutSwitch, in: level),
                  let support = level.cell(
                    x: pulloutSwitch.column, y: pulloutSwitch.row
                  ) else { continue }

            let root = Entity()
            root.name = "PulloutSwitch_\(pulloutSwitch.id.uuidString)"
            let previousRoot = previousRoots[root.name]
            let tint = color(for: pulloutSwitch.colorIndex, in: level)

            let badge = BlockMechanicIndicator.makePulloutSwitchBadge(color: tint)
            badge.position = BlockMechanicIndicator.frontPosition(
                column: pulloutSwitch.column,
                row: pulloutSwitch.row,
                pullDepth: support.pullDepth,
                in: level
            )
            root.addChild(badge)

            let pedestal = ModelEntity(
                mesh: .generateCylinder(height: 0.010, radius: 0.032),
                materials: [SimpleMaterial(
                    color: UIColor(white: 0.14, alpha: 1),
                    roughness: 0.55,
                    isMetallic: true
                )]
            )
            pedestal.name = "PulloutSwitchPedestal"
            pedestal.position = position
            root.addChild(pedestal)

            let button = ModelEntity(
                mesh: .generateCylinder(height: 0.012, radius: 0.023),
                materials: [SimpleMaterial(
                    color: tint,
                    roughness: 0.35,
                    isMetallic: false
                )]
            )
            button.name = "PulloutSwitchButton"
            button.position = position
            button.position.y += activeID == pulloutSwitch.id ? 0.006 : 0.012
            let buttonScale: SIMD3<Float> = activeID == pulloutSwitch.id
                ? [1.12, 0.55, 1.12] : .one
            button.scale = buttonScale
            root.addChild(button)

            // The top model is hidden inside the wall until its support is exposed;
            // the front badge remains visible at every depth.
            pedestal.isEnabled = isExposed(pulloutSwitch, in: level)
            button.isEnabled = pedestal.isEnabled
            layer.addChild(root)

            animate(
                badge,
                from: previousRoot?.findEntity(
                    named: BlockMechanicIndicator.rootName
                ),
                to: badge.position,
                scale: .one,
                relativeTo: root
            )
            animate(
                pedestal,
                from: previousRoot?.findEntity(named: pedestal.name),
                to: pedestal.position,
                scale: .one,
                relativeTo: root
            )
            animate(
                button,
                from: previousRoot?.findEntity(named: button.name),
                to: button.position,
                scale: buttonScale,
                relativeTo: root
            )
        }
    }

    private static func animate(
        _ entity: Entity,
        from previous: Entity?,
        to position: SIMD3<Float>,
        scale: SIMD3<Float>,
        relativeTo parent: Entity
    ) {
        guard let previous,
              previous.position != position || previous.scale != scale else {
            return
        }
        entity.position = previous.position
        entity.scale = previous.scale
        entity.move(
            to: Transform(
                scale: scale,
                rotation: entity.orientation,
                translation: position
            ),
            relativeTo: parent,
            duration: transitionDuration,
            timingFunction: .easeInOut
        )
    }
}
