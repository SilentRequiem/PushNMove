import RealityKit
import UIKit

/// Two soft lights for the original garden puzzle stage.
/// Lighting is visual-only and never modifies gameplay entities or rules.
enum StageLighting {
    static let rootName = "GardenLighting"

    static let keyIntensity: Float = 3_200
    static let fillIntensity: Float = 850

    static func make() -> Entity {
        let root = Entity()
        root.name = rootName

        let sunlight = DirectionalLight()
        sunlight.name = "WarmSunKey"
        sunlight.light.intensity = keyIntensity
        sunlight.light.color = .white
        root.addChild(sunlight)
        sunlight.look(
            at: [0, 0, 0],
            from: [-0.8, 1.2, 1.4],
            relativeTo: root
        )

        let fill = DirectionalLight()
        fill.name = "CoolSkyFill"
        fill.light.intensity = fillIntensity
        fill.light.color = .white
        root.addChild(fill)
        fill.look(
            at: [0, -0.05, 0],
            from: [1.1, 0.4, 0.9],
            relativeTo: root
        )

        return root
    }
}
