import Foundation

nonisolated enum BlockContactFace: Equatable, Hashable, Sendable {
    case front
    case left
    case right
}

nonisolated struct BlockContact: Equatable, Sendable {
    let cell: GridCellPosition
    let face: BlockContactFace
    let grabDirection: GridDirection
}

nonisolated enum GameActionKind: Equatable, Sendable {
    case walk(GridDirection)
    case continuousWalk
    case turn(GridDirection)
    case jump
    case airborneJump
    case airborneFall
    case fall(GridDirection)
    case grab
    case releaseGrab
    case push
    case pull
    case manhole
    case pulloutSwitch
    case resetSwitch
}

nonisolated struct ActionWaypoint: Equatable, Sendable {
    let player: PlayerState
    let pose: CharacterPose
    let duration: TimeInterval
    /// Extra height above `player`, in scene units (meters), not blocks.
    let verticalOffset: Float

    init(
        player: PlayerState,
        pose: CharacterPose,
        duration: TimeInterval,
        verticalOffset: Float = 0
    ) {
        self.player = player
        self.pose = pose
        self.duration = duration
        self.verticalOffset = verticalOffset
    }
}

nonisolated struct BlockDepthChange: Equatable, Sendable {
    let cell: GridCellPosition
    let before: UInt8
    let after: UInt8
}

nonisolated enum GadgetActionMetadata: Equatable, Sendable {
    case manhole(ManholeTraversal)
    case pulloutSwitch(PulloutSwitchActivation)
    case resetSwitch(ResetSwitchActivation)
}

/// Compact presentation data paired with an authoritative logical snapshot.
/// The level itself remains stored only once in the existing bounded history.
nonisolated struct GameActionEvent: Equatable, Sendable {
    let kind: GameActionKind
    let beforePlayer: PlayerState
    let afterPlayer: PlayerState
    let beforeGrabbedTarget: GridCellPosition?
    let afterGrabbedTarget: GridCellPosition?
    let beforeContact: BlockContact?
    let afterContact: BlockContact?
    let forwardWaypoints: [ActionWaypoint]
    let blockChanges: [BlockDepthChange]
    let gadget: GadgetActionMetadata?
    let movesSimultaneouslyWithBlocks: Bool
    let completedBefore: Bool
    let completedAfter: Bool

    var reverseWaypoints: [ActionWaypoint] {
        forwardWaypoints.reversed()
    }
}

nonisolated extension GameActionEvent {
    static func placeholder(player: PlayerState) -> GameActionEvent {
        GameActionEvent(
            kind: .turn(player.facing),
            beforePlayer: player,
            afterPlayer: player,
            beforeGrabbedTarget: nil,
            afterGrabbedTarget: nil,
            beforeContact: nil,
            afterContact: nil,
            forwardWaypoints: [],
            blockChanges: [],
            gadget: nil,
            movesSimultaneouslyWithBlocks: false,
            completedBefore: false,
            completedAfter: false
        )
    }
}

/// Returned after GameState has restored the authoritative snapshot. The UI
/// holds visuals at `event`'s after-state and plays its waypoints backward.
nonisolated struct RewindTransaction: Equatable, Sendable {
    let event: GameActionEvent
    let restoredLevel: Level
    let restoredPlayer: PlayerState
    let restoredMoveCount: Int
}
