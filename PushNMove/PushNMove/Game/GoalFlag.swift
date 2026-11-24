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
    static let faceBadgeName = "GoalFaceBadge"
    static let depthMarkerPrefix = "GoalVisualDepth_"
    static let particleCount = 8
    static let appearanceDuration: TimeInterval = 0.23

    // These offsets keep the flag behind the leading edge rather than
    // floating in front of the badge.
    private static var mountPosition: SIMD3<Float> {
        [
            -BoardRenderer.blockSize * 0.20,
            (BoardRenderer.blockSize + BoardRenderer.blockGap) / 2 + 0.006,
            -BoardRenderer.blockSize * 0.12
        ]
    }

    /// The goal sits on top of this authored cell, if the cell exists.
    /// A ground-level or empty goal retains the original free-standing marker.
    static func goalBlockCell(
        for goal: LevelGoal, in level: Level
    ) -> GridCellPosition? {
        guard goal.elevation > 0 else { return nil }
        let row = level.height - goal.elevation
        guard let cell = level.cell(x: goal.column, y: row),
              cell.isOccupied else {
            return nil
        }
        return GridCellPosition(x: goal.column, y: row)
    }

    /// Position of the leading front face. Uses current pull depth so the
    /// symbol and its flag always travel with the outermost face.
    static func facePosition(
        for goal: LevelGoal, in level: Level
    ) -> SIMD3<Float>? {
        guard let position = goalBlockCell(for: goal, in: level),
              let cell = level.cell(x: position.x, y: position.y) else {
            return nil
        }
        let center = BoardRenderer.blockCenter(
            x: position.x, y: position.y, in: level
        )
        return [
            center.x,
            center.y,
            BoardRenderer.frontZ(for: cell.pullDepth) + 0.006
        ]
    }

    private static func visualPosition(isExtended: Bool) -> SIMD3<Float> {
        var mount = mountPosition
        if !isExtended {
            mount.y -= displayHeight + 0.010
        }
        return mount
    }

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
        let blockPosition = facePosition(for: goal, in: level)
        let attachedToBlock = blockPosition != nil
        let blockDepth: UInt8 = goalBlockCell(for: goal, in: level)
            .flatMap { level.cell(x: $0.x, y: $0.y)?.pullDepth } ?? 0

        root.position = blockPosition
            ?? basePosition(for: goal, in: level)

        if attachedToBlock {
            root.addChild(makeFaceBadge())
            let depthMarker = Entity()
            depthMarker.name = depthMarkerPrefix + String(blockDepth)
            root.addChild(depthMarker)
        }

        // The flag retracts into the marked block at depth zero and rises
        // above its leading edge when the block is pulled outward.
        let flagVisual = Entity()
        flagVisual.name = visualName
        flagVisual.position = attachedToBlock
            ? visualPosition(isExtended: blockDepth > 0) : .zero
        flagVisual.scale = SIMD3<Float>(
            repeating: attachedToBlock && blockDepth == 0
                ? 0.001 : visualScale
        )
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
        if attachedToBlock {
            celebration.position = mountPosition
        }
        root.addChild(celebration)

        return root
    }

    /// Keep the badge on the moving block's outer face and raise/lower the
    /// pennant only when that block's pull depth actually changes.
    static func sync(
        _ flag: Entity, for goal: LevelGoal, in level: Level
    ) {
        guard let block = goalBlockCell(for: goal, in: level),
              let cell = level.cell(x: block.x, y: block.y),
              let front = facePosition(for: goal, in: level),
              let marker = flag.children.first(where: {
                  $0.name.hasPrefix(depthMarkerPrefix)
              }),
              let graphic = flag.findEntity(named: visualName) else {
            return
        }

        guard let previous = UInt8(
            marker.name.dropFirst(depthMarkerPrefix.count)
        ), previous != cell.pullDepth else {
            return
        }
        marker.name = depthMarkerPrefix + String(cell.pullDepth)

        flag.stopAllAnimations(recursive: false)
        var destination = flag.transform
        destination.translation = front
        flag.move(
            to: destination,
            relativeTo: flag.parent,
            duration: 0.14,
            timingFunction: .easeInOut
        )

        graphic.stopAllAnimations(recursive: false)
        let extended = cell.pullDepth > 0
        var reveal = graphic.transform
        reveal.translation = visualPosition(isExtended: extended)
        reveal.scale = SIMD3<Float>(
            repeating: extended ? visualScale : 0.001
        )
        graphic.move(
            to: reveal,
            relativeTo: flag,
            duration: appearanceDuration,
            timingFunction: .easeOut
        )
    }

    /// A small original emblem on the leading face of the goal block.
    /// Its simple target design is procedural and uses no external art.
    private static func makeFaceBadge() -> Entity {
        let root = Entity()
        root.name = faceBadgeName

        let plate = ModelEntity(
            mesh: .generateBox(
                size: [0.051, 0.051, 0.005],
                cornerRadius: 0.006
            ),
            materials: [
                SimpleMaterial(
                    color: .systemYellow,
                    roughness: 0.4,
                    isMetallic: false
                )
            ]
        )
        plate.name = "GoalBadgePlate"
        root.addChild(plate)

        let teal = ModelEntity(
            mesh: .generateSphere(radius: 0.014),
            materials: [UnlitMaterial(color: .systemTeal)]
        )
        teal.name = "GoalBadgeMark"
        teal.position.z = 0.007
        teal.scale.z = 0.22
        root.addChild(teal)

        let core = ModelEntity(
            mesh: .generateSphere(radius: 0.0045),
            materials: [UnlitMaterial(color: .white)]
        )
        core.name = "GoalBadgeCenter"
        core.position.z = 0.010
        core.scale.z = 0.3
        root.addChild(core)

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
