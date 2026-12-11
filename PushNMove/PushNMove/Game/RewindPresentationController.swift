import Foundation
import Observation

@MainActor
@Observable
final class RewindPresentationController {
    static let holdThreshold: TimeInterval = 0.32
    static let interEventDelay: TimeInterval = 0.06
    static let playbackScale: Double = 0.72

    private(set) var isRewinding = false
    private(set) var visualPlayerState: PlayerState?
    private(set) var pose: CharacterPose = .idle
    private(set) var verticalOffset: Float = 0
    private(set) var event: GameActionEvent?

    private var generation = 0

    func play(_ transaction: RewindTransaction) async {
        generation += 1
        let token = generation
        let action = transaction.event
        event = action
        isRewinding = true
        visualPlayerState = action.afterPlayer
        verticalOffset = 0

        if case .manhole(let traversal) = action.gadget {
            await reverseManhole(traversal, token: token)
        } else {
            await reverseWaypoints(action, token: token)
        }

        // A newer play or an explicit reconcile owns the presentation now.
        guard token == generation else { return }
        if Task.isCancelled {
            // The task was cancelled without a reconcile. Still finish, so
            // `isRewinding` can never stay true and lock out player input.
            visualPlayerState = nil
            verticalOffset = 0
            pose = action.beforeGrabbedTarget == nil ? .idle : .grab
            event = nil
            isRewinding = false
            return
        }
        visualPlayerState = transaction.restoredPlayer
        verticalOffset = 0
        pose = action.beforeGrabbedTarget == nil ? .idle : .grab
        event = nil
        isRewinding = false
    }

    func cancelAndReconcile(to player: PlayerState, isGrabbing: Bool) {
        generation += 1
        visualPlayerState = player
        verticalOffset = 0
        pose = isGrabbing ? .grab : .idle
        event = nil
        isRewinding = false
    }

    func clearVisualOverride() {
        visualPlayerState = nil
    }

    private func reverseWaypoints(_ action: GameActionEvent, token: Int) async {
        let points = action.reverseWaypoints
        guard let first = points.first else { return }
        visualPlayerState = first.player
        pose = reversePose(for: action.kind, segment: 0, fallback: first.pose)
        verticalOffset = first.verticalOffset

        for (index, point) in points.dropFirst().enumerated() {
            guard token == generation, !Task.isCancelled else { return }
            pose = reversePose(
                for: action.kind,
                segment: index + 1,
                fallback: point.pose
            )
            visualPlayerState = reverseMotionPlayer(
                point.player,
                for: action
            )
            verticalOffset = point.verticalOffset
            await wait(point.duration)
        }
    }

    private func reverseMotionPlayer(
        _ player: PlayerState,
        for action: GameActionEvent
    ) -> PlayerState {
        guard case .walk = action.kind else { return player }
        var moving = player
        // The character retraces the step while still facing the direction of
        // the recorded walk. The pre-action facing is restored at reconciliation.
        moving.facing = action.afterPlayer.facing
        moving.facingAngle = action.afterPlayer.facingAngle
        return moving
    }

    private func reverseManhole(_ traversal: ManholeTraversal, token: Int) async {
        visualPlayerState = traversal.end
        pose = .enterManhole
        verticalOffset = -BoardRenderer.blockSize * 0.55
        await wait(0.22)
        guard token == generation, !Task.isCancelled else { return }

        // Transfer while hidden; there is never a visible interpolation between portals.
        visualPlayerState = traversal.start
        pose = .emergeManhole
        await wait(0.18)
        guard token == generation, !Task.isCancelled else { return }
        verticalOffset = 0
        await wait(0.26)
    }

    private func reversePose(
        for kind: GameActionKind,
        segment: Int,
        fallback: CharacterPose
    ) -> CharacterPose {
        switch kind {
        case .walk, .continuousWalk, .turn: .walk
        case .jump, .airborneJump, .resetSwitch: .jump
        case .airborneFall: .fall
        case .fall: segment <= 1 ? .fall : .walk
        case .grab: .idle
        case .releaseGrab: .grab
        case .push: .pull
        case .pull: .push
        case .manhole: .enterManhole
        case .pulloutSwitch: fallback == .land ? .jump : fallback
        }
    }

    private func wait(_ duration: TimeInterval) async {
        let scaled = max(0.04, duration * Self.playbackScale)
        try? await Task.sleep(for: .seconds(scaled))
    }
}
