import Foundation
import RealityKit
import UIKit

/// An original, lightweight goal marker that replaces the temporary sphere.
/// The marker is a presentation entity; GameState still checks LevelGoal.
enum GoalFlag {
    static let rootName = "GoalMarker"
    static let poleHeight: Float = 0.135
    static let visualScale: Float = 0.53
    static let visualName = "FlagVisual"
    static var displayHeight: Float { poleHeight * visualScale }
    private static var celebrationStartY: Float {
        displayHeight - 0.015
    }
    static let celebrationName = "GoalCelebration"
    static let particleCount = 8

    static func basePosition(for goal: LevelGoal, in level: Level) -> SIMD3<Float> {
        let position = PlayerState(
            column: goal.column,
            depth: goal.depth,
            elevation: goal.elevation,
            facing: .up
        )
        var center = BoardRenderer.playerPosition(for: position, in: level)
        center.y -= BoardRenderer.blockSize * 0.34
        return center
    }

    static func make(for goal: LevelGoal, in level: Level) -> Entity {
        let root = Entity()
        root.name = rootName
        root.position = basePosition(for: goal, in: level)

        // Shrink the visible flag around its base without moving the goal
        // or making its separate celebration particles any smaller.
        let flagVisual = Entity()
        flagVisual.name = visualName
        flagVisual.scale = SIMD3<Float>(repeating: visualScale)
        root.addChild(flagVisual)

        let pole = ModelEntity(
            mesh: .generateCylinder(height: poleHeight, radius: 0.0045),
            materials: [
                SimpleMaterial(
                    color: UIColor(
                        red: 0.96, green: 0.94, blue: 0.82, alpha: 1
                    ),
                    roughness: 0.42,
                    isMetallic: false
                )
            ]
        )
        pole.name = "FlagPole"
        pole.position.y = poleHeight / 2
        flagVisual.addChild(pole)

        let foot = ModelEntity(
            mesh: .generateCylinder(height: 0.008, radius: 0.024),
            materials: [
                SimpleMaterial(
                    color: .systemTeal,
                    roughness: 0.55,
                    isMetallic: false
                )
            ]
        )
        foot.name = "FlagBase"
        foot.position.y = 0.004
        flagVisual.addChild(foot)

        let cap = ModelEntity(
            mesh: .generateSphere(radius: 0.009),
            materials: [UnlitMaterial(color: .systemYellow)]
        )
        cap.name = "FlagFinial"
        cap.position.y = poleHeight
        flagVisual.addChild(cap)

        let banner = ModelEntity(
            mesh: makePennantMesh(),
            materials: [
                UnlitMaterial(
                    color: UIColor(
                        red: 0.30, green: 0.93, blue: 0.66, alpha: 1
                    )
                )
            ]
        )
        banner.name = "FlagPennant"
        flagVisual.addChild(banner)

        let celebration = Entity()
        celebration.name = celebrationName
        celebration.isEnabled = false
        let colors: [UIColor] = [
            .systemYellow, .systemPink, .systemMint, .white
        ]

        for index in 0..<particleCount {
            let confetti = ModelEntity(
                mesh: .generateSphere(radius: 0.005),
                materials: [UnlitMaterial(color: colors[index % colors.count])]
            )
            confetti.name = "Confetti_\(index)"
            confetti.position = [0, celebrationStartY, 0.025]
            celebration.addChild(confetti)
        }
        root.addChild(celebration)

        return root
    }

    /// Trigger once on winning, reset on Undo or a new level.
    /// The particles shrink away rather than requiring timers or allocations.
    static func setCompleted(_ completed: Bool, on flag: Entity) {
        guard let celebration = flag.findEntity(named: celebrationName),
              celebration.isEnabled != completed else {
            return
        }

        celebration.isEnabled = completed
        guard completed else {
            celebration.stopAllAnimations(recursive: true)
            return
        }

        for (index, particle) in celebration.children.enumerated() {
            particle.stopAllAnimations(recursive: false)
            let angle = Float(index) * (Float.pi * 2 / Float(particleCount))
            var start = particle.transform
            start.translation = [0, celebrationStartY, 0.025]
            start.scale = SIMD3<Float>(repeating: 1)
            particle.transform = start

            var end = start
            end.translation = [
                cos(angle) * 0.085,
                celebrationStartY + sin(angle) * 0.075,
                0.03
            ]
            end.scale = SIMD3<Float>(repeating: 0.04)
            particle.move(
                to: end,
                relativeTo: celebration,
                duration: 0.72,
                timingFunction: .easeOut
            )
        }
    }

    private static func makePennantMesh() -> MeshResource {
        // A double-sided, notched little pennant hanging from the pole.
        // Front and rear faces use opposite winding for angled cameras.
        let outline: [SIMD3<Float>] = [
            [0, 0.121, 0.003],
            [0.058, 0.121, 0.003],
            [0.078, 0.093, 0.003],
            [0.058, 0.070, 0.003],
            [0, 0.070, 0.003]
        ]
        var descriptor = MeshDescriptor(name: "GoalPennant")
        let positions = outline + outline.map {
            SIMD3<Float>($0.x, $0.y, -0.003)
        }
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(
            Array(repeating: SIMD3<Float>(0, 0, 1), count: 5) +
            Array(repeating: SIMD3<Float>(0, 0, -1), count: 5)
        )
        descriptor.primitives = .triangles([
            0, 1, 2, 0, 2, 3, 0, 3, 4,
            5, 7, 6, 5, 8, 7, 5, 9, 8
        ])

        return (try? MeshResource.generate(from: [descriptor]))
            ?? .generateBox(size: [0.062, 0.045, 0.005])
    }
}
