import RealityKit
import UIKit

/// Highlights the whole movable piece the player can grab by recoloring
/// that piece's existing black edge outline, so the rainbow follows the
/// piece's real silhouette (concave corners included) and moves with it.
/// No extra geometry or collision is created.
enum TargetOutline {
    /// Kept as an empty marker entity so older scene setups still find it.
    static let name = "TargetMarker"
    /// Seconds for one trip around the color wheel.
    static let cyclePeriod: Double = 6

    /// The standard black edge material, restored when a piece stops being
    /// the target.
    static let blackEdge = SimpleMaterial(color: .black, roughness: 0.85, isMetallic: false)

    static func make() -> Entity {
        RainbowOutlineSystem.registerSystem()
        RainbowOutlineComponent.registerComponent()
        let marker = Entity()
        marker.name = name
        return marker
    }

    /// The `GroupRenderer` shape name of the piece containing `target`,
    /// or nil when there is nothing to highlight.
    static func shapeName(
        for target: (x: Int, y: Int)?,
        facing: GridDirection,
        in level: Level
    ) -> String? {
        guard facing != .down,
              let target,
              let cell = level.cell(x: target.x, y: target.y),
              cell.isOccupied else { return nil }
        let group = level.connectedGroup(atX: target.x, y: target.y)
        guard let first = group.min(by: { ($0.y, $0.x) < ($1.y, $1.x) }) else { return nil }
        return "Shape_\(first.x)_\(first.y)_\(cell.colorIndex)_\(group.count)"
    }

    /// Turns the rainbow on for the target piece's outline and back to
    /// black for every other piece. Cheap: it only touches entities whose
    /// state changes.
    static func sync(
        board: Entity,
        target: (x: Int, y: Int)?,
        facing: GridDirection,
        in level: Level
    ) {
        guard let layer = board.findEntity(named: "ShapeLayer") else { return }
        let highlighted = shapeName(for: target, facing: facing, in: level)
        for shape in layer.children {
            guard let outline = shape.findEntity(named: "Outline") else { continue }
            let wantsRainbow = shape.name == highlighted
            let hasRainbow = outline.components.has(RainbowOutlineComponent.self)
            if wantsRainbow && !hasRainbow {
                outline.components.set(RainbowOutlineComponent(period: cyclePeriod))
            } else if !wantsRainbow && hasRainbow {
                outline.components.remove(RainbowOutlineComponent.self)
                for edge in outline.children {
                    (edge as? ModelEntity)?.model?.materials = [blackEdge]
                }
            }
        }
    }
}

struct RainbowOutlineComponent: Component {
    var period: Double
}

/// Recolors every rainbow outline each frame, so the color drifts smoothly
/// without SwiftUI having to redraw the game view. With Reduce Motion on,
/// the outline holds one steady high-contrast color instead.
final class RainbowOutlineSystem: System {
    private static let query = EntityQuery(where: .has(RainbowOutlineComponent.self))
    private static let steady = UnlitMaterial(color: UIColor(red: 1, green: 0.84, blue: 0.1, alpha: 1))

    required init(scene: RealityKit.Scene) {}

    func update(context: SceneUpdateContext) {
        let now = CACurrentMediaTime()
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        for entity in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard entity.isEnabled,
                  let period = entity.components[RainbowOutlineComponent.self]?.period else { continue }
            let material: UnlitMaterial
            if reduceMotion {
                material = Self.steady
            } else {
                let hue = CGFloat((now / period).truncatingRemainder(dividingBy: 1))
                material = UnlitMaterial(
                    color: UIColor(hue: hue, saturation: 0.85, brightness: 1, alpha: 1)
                )
            }
            for child in entity.children {
                (child as? ModelEntity)?.model?.materials = [material]
            }
        }
    }
}
