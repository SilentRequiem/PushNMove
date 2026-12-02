import RealityKit
import UIKit

/// Loads the Quaternius model if it is bundled, with an original lightweight
/// fallback so the project keeps building before USDZ conversion is complete.
enum CharacterActor {
    static let rootName = "PlayerMarker"
    static let assetName = "QuaterniusHero"
    private static let importedName = "QuaterniusHeroVisual"
    private static let variantPrefix = "QuaterniusClip_"
    private static let fallbackName = "FallbackHeroVisual"
    private static let statePrefix = "CharacterPose_"
    private static let variantClips = [
        "Idle", "Walk", "Jump", "PickUp", "Shoot_OneHanded",
        "Walk_Carry", "StandUp", "Victory"
    ]

    /// A single reference transform is reused by every animation variant.
    /// Per-clip visual bounds are not stable for skeletal animation.
    private struct VisualCalibration {
        let scale: Float
        let offset: SIMD3<Float>
    }

    static func make(for player: PlayerState, in level: Level) -> Entity {
        let root = Entity()
        root.name = rootName
        root.position = BoardRenderer.playerPosition(for: player, in: level)
        root.orientation = orientation(forAngle: player.facingAngle)

        // Prefer the optional all-in-one USDZ with multiple named clips.
        if Bundle.main.url(forResource: assetName, withExtension: "usdz") != nil,
           let imported = try? Entity.load(named: assetName, in: .main) {
            imported.name = importedName
            let calibration = makeCalibration(from: imported)
            applyCalibration(calibration, to: imported)
            root.addChild(imported)
        } else {
            // Blender currently exports one clip per USDZ. Export the selected
            // Quaternius actions separately and show the active variant.
            var variants: [Entity] = []
            for clip in variantClips {
                let filename = assetName + "_" + clip
                guard Bundle.main.url(
                    forResource: filename, withExtension: "usdz"
                ) != nil,
                let variant = try? Entity.load(named: filename, in: .main) else {
                    continue
                }

                variant.name = variantPrefix + clip
                variants.append(variant)
            }

            if let reference = variants.first(where: {
                $0.name == variantPrefix + "Idle"
            }) ?? variants.first {
                let calibration = makeCalibration(from: reference)
                for variant in variants {
                    applyCalibration(calibration, to: variant)
                    variant.isEnabled = false
                    root.addChild(variant)
                }
            } else {
                root.addChild(makeFallback())
            }
        }

        applyPose(.idle, to: root)
        return root
    }

    static func update(
        _ root: Entity,
        for player: PlayerState,
        in level: Level,
        isAtReachableSurface: Bool,
        visualOffset: SIMD3<Float>,
        pose: CharacterPose
    ) {
        guard let board = root.parent else { return }
        let position = BoardRenderer.playerPosition(for: player, in: level)
            + contactOffset(
                for: player.facing,
                isAtReachableSurface: isAtReachableSurface
            )
            + visualOffset
        let facing = orientation(forAngle: player.facingAngle)

        if simd_distance(root.position, position) > 0.0005 ||
            simd_length(root.orientation.vector - facing.vector) > 0.001 {
            var transform = root.transform
            transform.translation = position
            transform.rotation = facing
            if pose == .push || pose == .pull {
                // Block depth is reflected immediately by GroupRenderer.
                // Keep the held character attached to that same update.
                root.transform = transform
            } else {
                let distance = simd_distance(root.position, position)
                root.move(
                    to: transform,
                    relativeTo: board,
                    duration: movementDuration(
                        for: pose,
                        distance: distance
                    ),
                    timingFunction: pose == .fall ? .linear : .easeInOut
                )
            }
        }

        applyPose(pose, to: root)
    }

    /// Keep a walking step visibly moving for most of the repeat window.
    /// Falls use the same world-space speed, so longer drops take
    /// proportionally longer without changing jump or block-contact timing.
    nonisolated static func movementDuration(for pose: CharacterPose) -> TimeInterval {
        switch pose {
        case .walk:
            return 0.35
        case .jump:
            return 0.22
        case .fall:
            return 0.35
        default:
            return 0.14
        }
    }

    nonisolated static func movementDuration(
        for pose: CharacterPose,
        distance: Float
    ) -> TimeInterval {
        guard pose == .fall else {
            return movementDuration(for: pose)
        }

        let walkingStepDistance = BoardRenderer.blockSize + BoardRenderer.blockGap
        let walkingSpeed = walkingStepDistance / Float(movementDuration(for: .walk))
        return TimeInterval(distance / walkingSpeed)
    }

    /// Match the walk cycle to the refined world-space step speed.
    static func animationPlaybackSpeed(for pose: CharacterPose) -> Float {
        pose == .walk ? 0.30 / 0.35 : 1
    }

    static let fallingPoseProgress: TimeInterval = 0.55

    private static func orientation(for direction: GridDirection) -> simd_quatf {
        let angle: Float
        switch direction {
        case .up:
            angle = .pi
        case .down:
            angle = 0
        case .left:
            angle = -.pi / 2
        case .right:
            angle = .pi / 2
        }
        return simd_quatf(angle: angle, axis: [0, 1, 0])
    }

    private static func orientation(forAngle angle: Float) -> simd_quatf {
        simd_quatf(angle: angle, axis: [0, 1, 0])
    }

    /// The logical player position leaves enough depth for unobstructed
    /// movement. Whenever a face is reachable, draw the character at that
    /// face so approaching, grabbing, and landing share one stable position.
    private static func contactOffset(
        for direction: GridDirection,
        isAtReachableSurface: Bool
    ) -> SIMD3<Float> {
        guard isAtReachableSurface else {
            return .zero
        }

        let reach = BoardRenderer.blockSize * 0.76
        switch direction {
        case .up:
            return [0, 0, -reach]
        case .down:
            return [0, 0, reach]
        case .left:
            return [-reach, 0, 0]
        case .right:
            return [reach, 0, 0]
        }
    }

    private static func makeCalibration(
        from reference: Entity
    ) -> VisualCalibration {
        let bounds = reference.visualBounds(
            recursive: true,
            relativeTo: reference
        )
        let scale = CharacterSizing.scale(
            referenceHeight: bounds.extents.y,
            blockSize: BoardRenderer.blockSize
        )

        // The logical position is the center of the old sphere marker.
        // Anchor the model's feet at the same floor contact point.
        // Use this SAME reference offset for all separate USDZ clips.
        let centerX = bounds.center.x.isFinite ? bounds.center.x : 0
        let centerZ = bounds.center.z.isFinite ? bounds.center.z : 0
        let floorY = bounds.min.y.isFinite ? bounds.min.y : 0
        return VisualCalibration(
            scale: scale,
            offset: [
                -centerX * scale,
                -floorY * scale - BoardRenderer.blockSize * 0.34,
                -centerZ * scale
            ]
        )
    }

    private static func applyCalibration(
        _ calibration: VisualCalibration,
        to imported: Entity
    ) {
        imported.scale = SIMD3<Float>(repeating: calibration.scale)
        imported.position = calibration.offset
    }

    private static func applyPose(_ pose: CharacterPose, to root: Entity) {
        let name = statePrefix + pose.rawValue
        if root.children.contains(where: { $0.name == name }) {
            return
        }

        for child in Array(root.children)
            where child.name.hasPrefix(statePrefix) {
            child.removeFromParent()
        }

        let marker = Entity()
        marker.name = name
        root.addChild(marker)

        if let imported = root.findEntity(named: importedName) {
            playImportedAnimation(for: pose, on: imported)
        } else if root.children.contains(where: {
            $0.name.hasPrefix(variantPrefix)
        }) {
            showVariant(for: pose, in: root)
        } else if let fallback = root.findEntity(named: fallbackName) {
            poseFallback(fallback, pose: pose)
        }
    }

    private static func variantClip(for pose: CharacterPose) -> String {
        switch pose {
        case .idle: return "Idle"
        case .walk: return "Walk"
        case .jump: return "Jump"
        case .fall: return "Jump"
        case .grab: return "Shoot_OneHanded"
        case .push, .pull: return "Walk_Carry"
        case .land, .emergeManhole: return "StandUp"
        case .enterManhole: return "PickUp"
        case .celebrate: return "Victory"
        }
    }

    private static func showVariant(
        for pose: CharacterPose,
        in root: Entity
    ) {
        let wanted = variantPrefix + variantClip(for: pose)
        let pickUp = pose == .grab
            ? root.findEntity(named: variantPrefix + "PickUp")
            : nil
        let fallback = root.findEntity(named: variantPrefix + "Idle")
        guard let selected = root.findEntity(named: wanted)
            ?? pickUp
            ?? fallback else {
            return
        }

        for child in root.children where child.name.hasPrefix(variantPrefix) {
            if child !== selected {
                child.stopAllAnimations(recursive: true)
            }
            child.isEnabled = child === selected
        }

        let options = collectAnimations(from: selected)
        guard let first = options.first else { return }
        selected.stopAllAnimations(recursive: true)
        let animation = (pose.loops || pose == .push || pose == .pull)
            ? first.clip.repeat(duration: 3_600)
            : first.clip
        let controller = first.entity.playAnimation(
            animation,
            transitionDuration: 0.1,
            startsPaused: pose == .fall
        )
        controller.speed = animationPlaybackSpeed(for: pose)
        if pose == .fall {
            controller.time = controller.duration * fallingPoseProgress
        }
    }

    private static func collectAnimations(
        from root: Entity
    ) -> [(entity: Entity, clip: AnimationResource)] {
        var options: [(entity: Entity, clip: AnimationResource)] = []

        func collect(_ node: Entity) {
            for clip in node.availableAnimations {
                options.append((node, clip))
            }
            for child in node.children {
                collect(child)
            }
        }

        collect(root)
        return options
    }

    private static func playImportedAnimation(
        for pose: CharacterPose,
        on imported: Entity
    ) {
        let options = collectAnimations(from: imported)
        let names = options.map { $0.clip.name ?? "" }
        guard let selected = CharacterMotion.preferredClipName(
            for: pose, from: names
        ), let match = options.first(where: { $0.clip.name == selected }) else {
            return
        }

        imported.stopAllAnimations(recursive: true)
        let clip = pose.loops
            ? match.clip.repeat(duration: 3_600)
            : match.clip
        let controller = match.entity.playAnimation(
            clip,
            transitionDuration: 0.12,
            startsPaused: pose == .fall
        )
        controller.speed = animationPlaybackSpeed(for: pose)
        if pose == .fall {
            controller.time = controller.duration * fallingPoseProgress
        }
    }

    private static func makeFallback() -> Entity {
        let root = Entity()
        root.name = fallbackName

        let jacket = SimpleMaterial(
            color: .systemTeal,
            roughness: 0.75,
            isMetallic: false
        )
        let skin = SimpleMaterial(
            color: .systemOrange,
            roughness: 0.8,
            isMetallic: false
        )
        let shoes = SimpleMaterial(
            color: .systemIndigo,
            roughness: 0.7,
            isMetallic: false
        )
        let eyes = SimpleMaterial(
            color: .black,
            roughness: 0.6,
            isMetallic: false
        )

        func piece(
            name: String,
            mesh: MeshResource,
            material: SimpleMaterial,
            position: SIMD3<Float>
        ) {
            let entity = ModelEntity(mesh: mesh, materials: [material])
            entity.name = name
            entity.position = position
            root.addChild(entity)
        }

        piece(
            name: "Torso",
            mesh: .generateBox(size: [0.034, 0.039, 0.026], cornerRadius: 0.008),
            material: jacket,
            position: [0, -0.005, 0]
        )
        piece(
            name: "Head",
            mesh: .generateSphere(radius: 0.023),
            material: skin,
            position: [0, 0.032, 0]
        )
        for side: Float in [-1, 1] {
            let sign = side
            piece(
                name: side < 0 ? "LeftEye" : "RightEye",
                mesh: .generateSphere(radius: 0.0035),
                material: eyes,
                position: [sign * 0.008, 0.034, 0.021]
            )
            piece(
                name: side < 0 ? "LeftArm" : "RightArm",
                mesh: .generateBox(size: [0.010, 0.031, 0.014], cornerRadius: 0.004),
                material: skin,
                position: [sign * 0.024, -0.006, 0]
            )
            piece(
                name: side < 0 ? "LeftLeg" : "RightLeg",
                mesh: .generateBox(size: [0.014, 0.025, 0.016], cornerRadius: 0.004),
                material: shoes,
                position: [sign * 0.009, -0.026, 0]
            )
        }

        return root
    }

    private static func poseFallback(_ actor: Entity, pose: CharacterPose) {
        let moving = pose == .walk || pose == .jump
        let airborne = pose == .fall
        let reaching = pose == .grab || pose == .push || pose == .pull

        for name in ["LeftArm", "RightArm", "LeftLeg", "RightLeg"] {
            guard let part = actor.findEntity(named: name) else { continue }

            var transform = part.transform
            if name.contains("Arm") {
                let angle: Float = reaching
                    ? -.pi / 2
                    : (airborne ? 0.72 : (moving ? 0.36 : 0))
                transform.rotation = simd_quatf(
                    angle: name.hasPrefix("Left") ? angle : -angle,
                    axis: [1, 0, 0]
                )
            } else {
                let angle: Float = airborne ? 0.82 : (moving ? 0.4 : 0)
                transform.rotation = simd_quatf(
                    angle: name.hasPrefix("Left") ? angle : -angle,
                    axis: [1, 0, 0]
                )
            }

            part.move(
                to: transform,
                relativeTo: actor,
                duration: 0.12,
                timingFunction: .easeInOut
            )
        }
    }
}
