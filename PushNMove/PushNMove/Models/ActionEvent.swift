import Foundation

enum BlockContactFace: Equatable {
    case front
    case left
    case right
}

struct BlockContact: Equatable {
    let cell: GridCellPosition
    let face: BlockContactFace
    let grabDirection: GridDirection
}

enum GameActionKind: Equatable {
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

struct ActionWaypoint: Equatable {
    let player: PlayerState
    let pose: CharacterPose
    let duration: TimeInterval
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

struct BlockDepthChange: Equatable {
    let cell: GridCellPosition
    let before: UInt8
    let after: UInt8
}

enum GadgetActionMetadata: Equatable {
    case manhole(ManholeTraversal)
    case pulloutSwitch(PulloutSwitchActivation)
    case resetSwitch(ResetSwitchActivation)
}

/// Compact presentation data paired with an authoritative logical snapshot.
/// The level itself remains stored only once in the existing bounded history.
struct GameActionEvent: Equatable {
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

extension GameActionEvent {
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
struct RewindTransaction: Equatable {
    let event: GameActionEvent
    let restoredLevel: Level
    let restoredPlayer: PlayerState
    let restoredMoveCount: Int
}
