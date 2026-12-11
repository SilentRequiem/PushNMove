import Foundation

/// Normalize every Quaternius animation against the Idle character.
/// USDZ skeletal bounds can under-report the visible mesh's full height.
nonisolated enum CharacterSizing {
    // Tuned against the 0.10 meter wall blocks on-device. The measured
    // static bounds under-report animated mesh extent, so use the established
    // original-character proportion rather than a route-specific multiplier.
    static let targetHeightInBlocks: Float = 0.40
    static let referenceSourceHeight: Float = 3.20

    static func scale(referenceHeight: Float, blockSize: Float) -> Float {
        let validHeight: Float
        if referenceHeight.isFinite &&
            referenceHeight > 0.01 &&
            referenceHeight < 50 {
            validHeight = referenceHeight
        } else {
            validHeight = referenceSourceHeight
        }
        return blockSize * targetHeightInBlocks / validHeight
    }

    static func footOffset(
        sourceFloorY: Float,
        scale: Float,
        blockSize: Float
    ) -> Float {
        let scaledFloorY = sourceFloorY.isFinite
            ? sourceFloorY * scale : 0
        return -scaledFloorY - blockSize * 0.34
    }
}

/// What the character should look like after a game action.
/// This is presentation state; GameState remains the source of truth.
nonisolated enum CharacterPose: String, Equatable, Sendable {
    case idle
    case walk
    case jump
    case grab
    case push
    case pull
    case fall
    case land
    case enterManhole
    case emergeManhole
    case celebrate

    var loops: Bool {
        switch self {
        case .idle, .walk:
            return true
        default:
            return false
        }
    }

    /// Quaternius packs can use different capitalization and separators.
    /// Carry and pickup clips are substitutes until dedicated push/pull
    /// animation is authored for the final character.
    var clipAliases: [String] {
        switch self {
        case .idle:
            return ["idle", "stand"]
        case .walk:
            return ["walk", "run"]
        case .jump:
            return ["jump"]
        case .grab:
            // Source glTF animation #11 (one-based) is Shoot_OneHanded.
            // It is preferred over PickUp for the grabbing gesture.
            return ["shootonehanded", "pickup", "pick", "idle"]
        case .push, .pull:
            return [
                "walkwhilecarrying", "walkcarrying", "walkcarry",
                "runwhilecarrying", "runcarrying", "carry", "walk"
            ]
        case .fall:
            // Falling samples and holds the airborne portion of Jump instead
            // of replaying its upward root motion.
            return ["jump", "idle", "stand"]
        case .land:
            return ["standup", "land", "idle"]
        case .enterManhole:
            return ["pickup", "pick", "jump", "idle"]
        case .emergeManhole:
            return ["standup", "jump", "idle"]
        case .celebrate:
            return ["victory", "celebrate", "idle"]
        }
    }
}

nonisolated enum CharacterMotion {
    struct FallTransition: Equatable {
        let ledge: PlayerState
        let landing: PlayerState
    }

    /// GameState resolves gravity immediately. Presentation first walks to
    /// this unsupported waypoint, then drops vertically to the logical result.
    static func fallTransition(
        before: PlayerState,
        after: PlayerState
    ) -> FallTransition? {
        guard after.elevation < before.elevation else { return nil }

        var ledge = after
        ledge.elevation = before.elevation
        return FallTransition(ledge: ledge, landing: after)
    }

    static func acceptsInput(during fall: FallTransition?) -> Bool {
        fall == nil
    }

    static func acceptsManholeInput(during traversal: ManholeTraversal?) -> Bool {
        traversal == nil
    }

    static func acceptsPulloutSwitchInput(
        during activation: PulloutSwitchActivation?
    ) -> Bool {
        activation == nil
    }

    static func acceptsResetSwitchInput(
        during activation: ResetSwitchActivation?
    ) -> Bool {
        activation == nil
    }

    /// A precise action result chooses the pose, not UI text and not how
    /// the block renderer happens to animate.
    static func pose(
        for action: PlayerAction,
        before: PlayerState,
        after: PlayerState,
        levelChanged: Bool,
        wasGrabbing: Bool,
        isGrabbing: Bool,
        isComplete: Bool
    ) -> CharacterPose {
        if isComplete {
            return .celebrate
        }

        let changedPosition =
            before.column != after.column ||
            before.depth != after.depth ||
            before.elevation != after.elevation

        switch action {
        case .grab:
            return isGrabbing ? .grab : .idle

        case .releaseGrab, .undo, .reset:
            return .idle

        case .jump:
            return after.elevation > before.elevation ? .jump : .idle

        case .move(let direction):
            if wasGrabbing {
                guard levelChanged else {
                    return isGrabbing ? .grab : .idle
                }
                return direction == .up ? .push : .pull
            }

            if after.elevation < before.elevation {
                return .fall
            }
            return changedPosition ? .walk : .idle

        case .push:
            return levelChanged ? .push : .idle

        case .pull:
            return levelChanged ? .pull : .idle
        }
    }

    static func restingPose(isGrabbing: Bool, isComplete: Bool) -> CharacterPose {
        if isComplete { return .celebrate }
        return isGrabbing ? .grab : .idle
    }

    /// Returns the best animation in the Quaternius USDZ hierarchy.
    /// Exact matches win before fuzzy matches, so Walk does not
    /// accidentally select WalkWhileCarrying.
    static func preferredClipName(
        for pose: CharacterPose,
        from availableNames: [String]
    ) -> String? {
        let names = availableNames.map {
            (raw: $0, key: normalizedClipName($0))
        }

        for alias in pose.clipAliases {
            if let exact = names.first(where: { $0.key == alias }) {
                return exact.raw
            }
        }

        for alias in pose.clipAliases {
            if let partial = names.first(where: {
                $0.key.hasSuffix(alias) || $0.key.hasPrefix(alias)
            }) {
                return partial.raw
            }
        }

        return nil
    }

    private static func normalizedClipName(_ name: String) -> String {
        String(name.lowercased().filter { $0.isLetter || $0.isNumber })
    }
}
