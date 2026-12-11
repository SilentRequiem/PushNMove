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

    /// How the character is drawn. `singleSkeleton` is the default: one
    /// skinned model with every clip played on its skeleton. The other modes
    /// exist to isolate rendering problems on a device (Debug HUD menu).
    enum RenderMode: String, CaseIterable, Identifiable {
        case singleSkeleton
        case legacyVariants
        case idleSkeleton
        case simpleFigure

        var id: String { rawValue }
        var title: String {
            switch self {
            case .singleSkeleton: "Single Skeleton (default)"
            case .legacyVariants: "Legacy Clip Models"
            case .idleSkeleton: "Mac Skeletal Character (Experimental)"
            case .simpleFigure: "Simple Figure"
            }
        }
    }

    static let renderModeKey = "PushNMove.debug.characterRenderMode.v1"

    static var renderMode: RenderMode {
        get {
            if ProcessInfo.processInfo.isiOSAppOnMac {
#if DEBUG
                // The asynchronously prepared skeletal path is the production
                // Mac default. simpleFigure remains an explicit developer
                // fallback while resource or rendering issues are investigated.
                let configuredMode = UserDefaults.standard.string(forKey: renderModeKey)
                    .flatMap { RenderMode(rawValue: $0) }
                return configuredMode == RenderMode.simpleFigure
                    ? RenderMode.simpleFigure
                    : RenderMode.idleSkeleton
#else
                return .idleSkeleton
#endif
            }
#if DEBUG
            return UserDefaults.standard.string(forKey: renderModeKey)
                .flatMap(RenderMode.init(rawValue:)) ?? .singleSkeleton
#else
            return .singleSkeleton
#endif
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: renderModeKey) }
    }

    private static let skeletonName = "QuaterniusSkeletonVisual"

    /// Loaded once per launch and cloned for each level, instead of reading
    /// several USDZ files from disk every time a level loads.
    private struct SkeletonLibrary {
        let prototype: Entity
        /// Child-index path from the prototype root to the animated entity.
        let animatedPath: [Int]
        let clips: [String: AnimationResource]
        let calibration: VisualCalibration
    }

    private static var cachedSkeletonLibrary: SkeletonLibrary?
    private static var skeletonLibraryLoadFailed = false
    private static var cachedIdleSkeletonLibrary: SkeletonLibrary?
    private static var idleSkeletonLoadFailed = false
    private static var idlePreparationTask: Task<Bool, Never>?

    static func make(for player: PlayerState, in level: Level) -> Entity {
        CharacterMotionComponent.registerComponent()
        let root = Entity()
        root.name = rootName
        root.position = BoardRenderer.playerPosition(for: player, in: level)
        root.orientation = orientation(forAngle: player.facingAngle)

        switch renderMode {
        case .simpleFigure:
            root.addChild(makeFallback())
            applyPose(.idle, to: root)
            return root
        case .singleSkeleton:
            if let library = skeletonLibrary() {
                let visual = library.prototype.clone(recursive: true)
                visual.name = skeletonName
                applyCalibration(library.calibration, to: visual)
                root.addChild(visual)
                applyPose(.idle, to: root)
                return root
            }
            // Fall through to the legacy loader if the assets are missing.
        case .idleSkeleton:
            if let library = cachedIdleSkeletonLibrary {
                let visual = library.prototype.clone(recursive: true)
                visual.name = skeletonName + "IdleOnly"
                applyCalibration(library.calibration, to: visual)
                root.addChild(visual)
                applyPose(.idle, to: root)
                return root
            }
            // The async preparation path installs the USDZ on the next scene
            // revision. Keep this first frame safe and playable meanwhile.
            print("[CharacterLoading] idle model not prepared; using fallback")
            root.addChild(makeFallback())
            applyPose(.idle, to: root)
            return root
        case .legacyVariants:
            break
        }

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
        contact: BlockContact?,
        followsLiveSimulation: Bool = false,
        visualOffset: SIMD3<Float>,
        pose: CharacterPose
    ) {
        guard let board = root.parent else { return }
        let base = BoardRenderer.playerPosition(for: player, in: level)
        let position = base
            + contactOffset(for: contact, from: base, in: level)
            + visualOffset
        let facing = orientation(forAngle: player.facingAngle)
        let destination = Transform(scale: .one, rotation: facing, translation: position)
        var motion = root.components[CharacterMotionComponent.self]
            ?? CharacterMotionComponent()

        func arrives(_ a: Transform, at b: Transform) -> Bool {
            simd_distance(a.translation, b.translation) <= 0.0005
                && simd_length(a.rotation.vector - b.rotation.vector) <= 0.001
        }

        if followsLiveSimulation || pose == .push || pose == .pull {
            // Live walking and jumping update every frame, and held blocks
            // move with GroupRenderer immediately: follow exactly. Starting a
            // new glide each frame made the model trail behind and overlap
            // glides, which is what desynced and stretched it.
            if motion.glide != nil || !arrives(root.transform, at: destination) {
                motion.glide?.stop()
                motion.glide = nil
                root.transform = destination
            }
        } else if motion.target.map({ !arrives($0, at: destination) }) ?? true {
            // A new destination: replace any glide still running, never stack.
            motion.glide?.stop()
            motion.glide = nil
            let distance = simd_distance(root.position, position)
            if arrives(root.transform, at: destination) {
                root.transform = destination
            } else {
                motion.glide = root.move(
                    to: destination,
                    relativeTo: board,
                    duration: movementDuration(for: pose, distance: distance),
                    timingFunction: pose == .fall ? .linear : .easeInOut
                )
            }
        }
        motion.target = destination
        root.components.set(motion)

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

    /// Gap left between the character's front and a block face it can grab.
    static let contactSkin: Float = 0.03

    /// Draws the character up against the block face it is facing whenever
    /// that block is in reach, so standing ready to grab and holding a block
    /// look the same distance from the block.
    private static func contactOffset(
        for contact: BlockContact?,
        from base: SIMD3<Float>,
        in level: Level
    ) -> SIMD3<Float> {
        guard let contact,
              let cell = level.cell(x: contact.cell.x, y: contact.cell.y) else {
            return .zero
        }
        let center = BoardRenderer.blockCenter(
            x: contact.cell.x, y: contact.cell.y, in: level
        )
        let half = BoardRenderer.blockSize / 2
        let limit = BoardRenderer.blockSize
        switch contact.face {
        case .front:
            let face = BoardRenderer.frontZ(for: cell.pullDepth) + contactSkin
            return [0, 0, max(-limit, min(0, face - base.z))]
        case .left:
            // The player stands left of the block, facing right.
            let face = center.x - half - contactSkin
            return [min(limit, max(0, face - base.x)), 0, 0]
        case .right:
            let face = center.x + half + contactSkin
            return [max(-limit, min(0, face - base.x)), 0, 0]
        }
    }

    private static func makeCalibration(
        from reference: Entity,
        inParentSpace: Bool = false
    ) -> VisualCalibration {
        // The experimental Mac USDZ path can contain a root rotation.
        // Measuring relative to the model itself would then treat its local Z
        // extent as depth instead of the scene's vertical axis. Stage that
        // path under an unrotated parent so scale and foot alignment are
        // computed in board coordinates before attachment.
        let calibrationSpace: Entity?
        if inParentSpace {
            let space = Entity()
            space.addChild(reference)
            calibrationSpace = space
        } else {
            calibrationSpace = nil
        }
        let bounds = reference.visualBounds(
            recursive: true,
            relativeTo: calibrationSpace ?? reference
        )
        if inParentSpace {
            reference.removeFromParent()
        }
        let fallbackBounds: BoundingBox?
        if inParentSpace {
            let fallback = makeFallback()
            fallbackBounds = fallback.visualBounds(
                recursive: true,
                relativeTo: fallback
            )
        } else {
            fallbackBounds = nil
        }
        let scale: Float
        if let fallbackBounds,
           bounds.extents.y.isFinite,
           bounds.extents.y > 0.01,
           fallbackBounds.extents.y.isFinite,
           fallbackBounds.extents.y > 0.01 {
            // The Mac experiment must match the actual fallback geometry,
            // n#imageLiteral(resourceName: "Screenshot 2026-12-11 at 1.59.28 PM.png")ot an independent historical height constant.
            scale = fallbackBounds.extents.y / bounds.extents.y
        } else {
            scale = CharacterSizing.scale(
                referenceHeight: bounds.extents.y,
                blockSize: BoardRenderer.blockSize
            )
        }

        // The logical position is the center of the old sphere marker.
        // Anchor the model's feet at the same floor contact point.
        // Apply the final scale to the measured bounds before calculating the
        // foot offset. This keeps the scale operation singular and makes the
        // anchor explicit for both Idle and Walk.
        // Use this SAME reference offset for all separate USDZ clips.
        let centerX = bounds.center.x.isFinite ? bounds.center.x : 0
        let centerZ = bounds.center.z.isFinite ? bounds.center.z : 0
        let targetCenterX = fallbackBounds?.center.x.isFinite == true
            ? fallbackBounds?.center.x ?? 0 : 0
        let targetCenterZ = fallbackBounds?.center.z.isFinite == true
            ? fallbackBounds?.center.z ?? 0 : 0
        let targetFloorY = fallbackBounds?.min.y.isFinite == true
            ? fallbackBounds?.min.y ?? 0 : -BoardRenderer.blockSize * 0.34
        let offset: SIMD3<Float>
        if inParentSpace {
            offset = [
                targetCenterX - centerX * scale,
                targetFloorY - (bounds.min.y.isFinite ? bounds.min.y * scale : 0),
                targetCenterZ - centerZ * scale
            ]
        } else {
            offset = [
                -centerX * scale,
                CharacterSizing.footOffset(
                    sourceFloorY: bounds.min.y,
                    scale: scale,
                    blockSize: BoardRenderer.blockSize
                ),
                -centerZ * scale
            ]
        }
        return VisualCalibration(
            scale: scale,
            offset: offset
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

        // Rapid pose changes (tapping, quick turns) used to start a new
        // blended clip while earlier blends were still running; stacked
        // skeletal blends distort the mesh. Cut instead of blending then.
        var motion = root.components[CharacterMotionComponent.self]
            ?? CharacterMotionComponent()
        let now = CACurrentMediaTime()
        let transition: TimeInterval = now - motion.lastPoseChange < 0.2 ? 0 : 0.12
        motion.lastPoseChange = now
        motion.poseAnimation?.stop()
        motion.poseAnimation = nil
        root.components.set(motion)

        if let skeleton = root.findEntity(named: skeletonName)
            ?? root.findEntity(named: skeletonName + "IdleOnly") {
            let library = skeleton.name == skeletonName + "IdleOnly"
                ? cachedIdleSkeletonLibrary
                : cachedSkeletonLibrary
            let controller = playSkeletonAnimation(
                for: pose, on: skeleton, transition: transition, library: library
            )
            if var motion = root.components[CharacterMotionComponent.self] {
                motion.poseAnimation = controller
                root.components.set(motion)
            }
        } else if let imported = root.findEntity(named: importedName) {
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

    /// Loads the Idle model once, plus the clip from each other USDZ. All of
    /// the exported files share one 23-joint skeleton, so every clip can play
    /// on the single Idle model. This replaces enabling and disabling eight
    /// separate skinned models, which restarted blended animations on
    /// freshly enabled meshes whenever the pose changed.
    private static func skeletonLibrary() -> SkeletonLibrary? {
        if let cachedSkeletonLibrary { return cachedSkeletonLibrary }
        if skeletonLibraryLoadFailed { return nil }

        let baseName = assetName + "_Idle"
        guard Bundle.main.url(forResource: baseName, withExtension: "usdz") != nil,
              let prototype = try? Entity.load(named: baseName, in: .main),
              let animatedPath = pathToFirstAnimatedEntity(in: prototype) else {
            skeletonLibraryLoadFailed = true
            return nil
        }

        var clips: [String: AnimationResource] = [:]
        if let idle = collectAnimations(from: prototype).first?.clip {
            clips["Idle"] = idle
        }
        for clip in variantClips where clips[clip] == nil {
            let filename = assetName + "_" + clip
            guard Bundle.main.url(forResource: filename, withExtension: "usdz") != nil,
                  let source = try? Entity.load(named: filename, in: .main),
                  let animation = collectAnimations(from: source).first?.clip else {
                continue
            }
            clips[clip] = animation
        }

        let library = SkeletonLibrary(
            prototype: prototype,
            animatedPath: animatedPath,
            clips: clips,
            calibration: makeCalibration(from: prototype)
        )
        cachedSkeletonLibrary = library
        return library
    }

    /// Prepares the Mac experiment's clips individually on one Idle skeleton.
    /// This is intentionally separate from `skeletonLibrary()`, which still
    /// loads the complete animation set for the mobile path.
    @MainActor
    static func prepareIdleModel() async -> Bool {
        if cachedIdleSkeletonLibrary != nil {
            print("[CharacterLoading] idle model cache reused")
            return true
        }
        if idleSkeletonLoadFailed { return false }

        if let idlePreparationTask {
            print("[CharacterLoading] Mac animation preparation already running")
            return await idlePreparationTask.value
        }

        let task = Task { @MainActor in
            await loadMacAnimationModel()
        }
        idlePreparationTask = task
        let result = await task.value
        idlePreparationTask = nil
        return result
    }

    @MainActor
    private static func loadMacAnimationModel() async -> Bool {

        let startedAt = Date()
        let baseName = assetName + "_Idle"
        print("[CharacterLoading] idle model loading started resource=\(baseName).usdz")
        guard Bundle.main.url(forResource: baseName, withExtension: "usdz") != nil else {
            idleSkeletonLoadFailed = true
            print("[CharacterLoading] idle model missing")
            return false
        }

        do {
            let prototype = try await Entity(named: baseName, in: .main)
            print("[CharacterLoading] idle entity created elapsed=\(String(format: "%.3f", Date().timeIntervalSince(startedAt)))s")
            guard let animatedPath = pathToFirstAnimatedEntity(in: prototype) else {
                idleSkeletonLoadFailed = true
                print("[CharacterLoading] idle skeletal resource missing")
                return false
            }
            let idleDuration = Date().timeIntervalSince(startedAt)
            let idleClip = collectAnimations(from: prototype).first?.clip
            print("[CharacterLoading] idle resource ready elapsed=\(String(format: "%.3f", idleDuration))s")

            var clips: [String: AnimationResource] = [:]
            if let idleClip { clips["Idle"] = idleClip }

            // Keep one skinned Idle mesh and retain only AnimationResources for
            // the optional actions. This avoids cloning a complete character
            // for every pose and keeps Mac loading separate from mobile.
            let optionalClips = [
                "Walk", "Jump", "PickUp", "Shoot_OneHanded",
                "Walk_Carry", "StandUp", "Victory"
            ]
            for clipName in optionalClips {
                if Task.isCancelled { return false }

                let resourceName = assetName + "_" + clipName
                let resourceStartedAt = Date()
                guard Bundle.main.url(
                    forResource: resourceName,
                    withExtension: "usdz"
                ) != nil else {
                    print("[CharacterLoading] resource missing clip=\(clipName)")
                    continue
                }

                do {
                    let source = try await Entity(named: resourceName, in: .main)
                    guard !Task.isCancelled else { return false }
                    let extractionStartedAt = Date()
                    if let clip = collectAnimations(from: source).first?.clip {
                        clips[clipName] = clip
                        let loadElapsed = Date().timeIntervalSince(resourceStartedAt)
                        let extractionElapsed = Date().timeIntervalSince(extractionStartedAt)
                        print("[CharacterLoading] resource ready clip=\(clipName) load=\(String(format: "%.3f", loadElapsed))s retargeting=\(String(format: "%.3f", extractionElapsed))s")
                    } else {
                        print("[CharacterLoading] animation missing clip=\(clipName) elapsed=\(String(format: "%.3f", Date().timeIntervalSince(resourceStartedAt)))s")
                    }
                } catch {
                    print("[CharacterLoading] resource failed clip=\(clipName) elapsed=\(String(format: "%.3f", Date().timeIntervalSince(resourceStartedAt)))s error=\(error)")
                }
            }

            let library = SkeletonLibrary(
                prototype: prototype,
                animatedPath: animatedPath,
                clips: clips,
                calibration: makeCalibration(
                    from: prototype,
                    inParentSpace: true
                )
            )
            cachedIdleSkeletonLibrary = library
            print("[CharacterLoading] Mac animation model ready elapsed=\(String(format: "%.3f", Date().timeIntervalSince(startedAt)))s clips=\(clips.keys.sorted().joined(separator: ","))")
            return true
        } catch {
            idleSkeletonLoadFailed = true
            print("[CharacterLoading] idle model failed elapsed=\(String(format: "%.3f", Date().timeIntervalSince(startedAt)))s error=\(error)")
            return false
        }
    }

    private static func pathToFirstAnimatedEntity(in root: Entity) -> [Int]? {
        if !root.availableAnimations.isEmpty { return [] }
        for (index, child) in root.children.enumerated() {
            if let path = pathToFirstAnimatedEntity(in: child) {
                return [index] + path
            }
        }
        return nil
    }

    private static func entity(at path: [Int], in root: Entity) -> Entity? {
        var current = root
        for index in path {
            guard index < current.children.count else { return nil }
            current = current.children[index]
        }
        return current
    }

    @discardableResult
    private static func playSkeletonAnimation(
        for pose: CharacterPose,
        on skeleton: Entity,
        transition: TimeInterval,
        library: SkeletonLibrary?
    ) -> AnimationPlaybackController? {
        guard let library,
              let animated = entity(at: library.animatedPath, in: skeleton),
              let clip = library.clips[variantClip(for: pose)]
                ?? library.clips["Idle"] else {
            return nil
        }

        // One skeleton, one animation layer: the new clip replaces the old
        // one with a short blend. Nothing is stopped, hidden, or re-enabled.
        let animation = (pose.loops || pose == .push || pose == .pull)
            ? clip.repeat(duration: 3_600)
            : clip
        let controller = animated.playAnimation(
            animation,
            transitionDuration: transition,
            startsPaused: pose == .fall
        )
        controller.speed = animationPlaybackSpeed(for: pose)
        if pose == .fall {
            controller.time = controller.duration * fallingPoseProgress
        }
        return controller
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

/// Presentation bookkeeping for the character root: the glide in progress
/// and the clip playing, so new ones replace them instead of stacking.
struct CharacterMotionComponent: Component {
    var target: Transform?
    var glide: AnimationPlaybackController?
    var poseAnimation: AnimationPlaybackController?
    var lastPoseChange: TimeInterval = 0
}
