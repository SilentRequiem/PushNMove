//
//  GameState.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//



import Foundation
import Observation
import simd

/// Holds the puzzle rules. RealityKit only displays the result.
@Observable
nonisolated final class GameState {

    static let maxPullDepth: UInt8 = 3
    static let maxPlayerDepth = 5

    
    static let maxHistorySteps = 100

    /// Saves the board and player before a successful action.
    private struct Snapshot {
        let level: Level
        let player: PlayerState
        let moveCount: Int
        let reachedFlagByWalking: Bool
        let grabbedTarget: GridCellPosition?
        let event: GameActionEvent
        let manholeTraversal: ManholeTraversal?
        let pulloutSwitchActivation: PulloutSwitchActivation?
        let resetSwitchActivation: ResetSwitchActivation?
    }

    private var undoStack: [Snapshot] = []
    private var continuousStart: Snapshot?
    private var continuousWaypoints: [ActionWaypoint] = []
    /// Grid cells entered during the current continuous walk. Each one
    /// counts as a move, so walking scores the same as stepping.
    private var continuousCellsEntered = 0
    private var continuousElapsed: TimeInterval = 0
    private var lastContinuousWaypointAt: TimeInterval = 0
    private var lastGrabAnalogStepAt: TimeInterval = -.infinity
    /// Runs across the per-step transactions of a held grab, so the repeat
    /// interval survives each block step instead of resetting every tick.
    private var grabAnalogClock: TimeInterval = 0
    private var airborneStart: Snapshot?
    private var airborneWaypoints: [ActionWaypoint] = []
    private var lastAirborneWaypointAt: TimeInterval = 0
    private(set) var airborneMovement: AirborneMovement?

    static let continuousWalkingSpeed: Float = 1 / 0.35
    static let continuousCollisionRadius: Float = 0.28
    static let maximumSimulationStep: Float = 0.10
    static let maximumTurningSpeed: Float = .pi * 4
    static let airborneMaximumSpeed: Float = 1.30
    static let airborneAcceleration: Float = 4.0
    static let airborneLaunchVelocity: Float = 6.2
    static let airborneGravity: Float = 16.0
    static let airborneMaximumSubstep: TimeInterval = 1.0 / 120.0

    var isAirborne: Bool { airborneMovement != nil }
    var airborneVerticalOffset: Float {
        airborneMovement?.verticalOffset ?? 0
    }

    var hasContextualJumpTarget: Bool {
        if manhole(at: player) != nil { return true }
        guard player.elevation == 0 else { return false }
        let landing = stepped(from: player, toward: player.facing)
        return level.resetSwitches.contains {
            $0.column == landing.column && $0.depth == landing.depth
        }
    }

    /// The block held by the player. Grabbing is an input state, not a move.
    private(set) var grabbedTarget: GridCellPosition?

    /// A raised goal flag finishes only when approached on foot, not by
    /// jumping or simply landing on the top of its supporting block.
    private var reachedFlagByWalking = false

    var isGrabbing: Bool {
        grabbedTarget != nil
    }

    var canGrab: Bool {
        targetBlock != nil
            && hasSupport(player, in: level)
            && !isBlocked(player, in: level)
    }

    /// Specific reasons a block cannot move, shared by input and UI feedback.
    private enum BlockMoveFailure: Error {
        case noTarget
        case noFooting
        case playerObstructed
        case groupDepthMismatch
        case supportingGroup
        case fullyExtended
        case fullyRetracted
        case outOfBounds
        case clearanceBlocked
        case wouldLoseFooting

        var message: String {
            switch self {
            case .noTarget:
                return "No reachable block to move."
            case .noFooting:
                return "You need solid footing to move a block."
            case .playerObstructed:
                return "You cannot move while inside another block."
            case .groupDepthMismatch:
                return "Connected blocks must be at the same depth."
            case .supportingGroup:
                return "You cannot move the block you are standing on."
            case .fullyExtended:
                return "The block is fully pulled out (3/3)."
            case .fullyRetracted:
                return "The block is fully pushed in (0/3)."
            case .outOfBounds:
                return "There is not enough room to move with the block."
            case .clearanceBlocked:
                return "Another block is in your way."
            case .wouldLoseFooting:
                return "You would lose your footing."
            }
        }
    }

    private struct BlockMoveCandidate {
        let level: Level
        let player: PlayerState
        let groupCount: Int
    }

    var canUndo: Bool {
        !undoStack.isEmpty
    }

    var historyCount: Int {
        undoStack.count
    }

    var latestActionEvent: GameActionEvent? {
        undoStack.last?.event
    }

    // Actual movement, jumps and block changes, excluding turns in place.
    private(set) var moveCount = 0
    private(set) var lastManholeTraversal: ManholeTraversal?
    private(set) var lastPulloutSwitchActivation: PulloutSwitchActivation?
    private(set) var lastResetSwitchActivation: ResetSwitchActivation?
    private(set) var lastRewindTransaction: RewindTransaction?

    
    
    var level: Level
    var player: PlayerState
    var statusText = "Move toward the wall to reach a block."

    
    private let initialLevel: Level
    private let initialPlayer: PlayerState
    /// The level and player as play began (what Restart returns to).
    var startingLevel: Level { initialLevel }
    var startingPlayer: PlayerState { initialPlayer }

    let goal: LevelGoal?

    /// Checks whether the player has finished the current level.
    var isComplete: Bool {
        guard let goal else {
            return false
        }

        if goal.flagBlockCell(in: level) != nil {
            // The flag moves with the outward face of the block.
            // Its old, authored depth is no longer a finish location.
            return reachedFlagByWalking
                && goal.isAtRaisedFlag(by: player, in: level)
        }

        // Ground and other standalone goals keep their original behavior.
        return goal.isReached(by: player)
    }

    init(
        level: Level? = nil,
        start: PlayerState? = nil,
        goal: LevelGoal? = nil
    ) {
        let startingLevel = level ?? Self.makePrototypeLevel()

        let startingPlayer = start ?? PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )

        self.level = startingLevel
        self.player = startingPlayer
        self.initialLevel = startingLevel
        self.initialPlayer = startingPlayer
        self.goal = goal
    }

    /// Captures only logical values that can affect future authoritative
    /// transitions. Search presentation, history, and camera state are excluded.
    func simulationSnapshot() -> GameSimulationSnapshot {
        GameSimulationSnapshot(
            level: level,
            player: player,
            grabbedTarget: grabbedTarget,
            reachedFlagByWalking: reachedFlagByWalking
        )
    }

    /// Restores an isolated solver branch without creating rewind history.
    /// This is intentionally internal and is never used by active gameplay.
    func restoreSimulationSnapshot(_ snapshot: GameSimulationSnapshot) {
        level = snapshot.level
        player = snapshot.player
        grabbedTarget = snapshot.grabbedTarget
        reachedFlagByWalking = snapshot.reachedFlagByWalking
        moveCount = 0
        undoStack.removeAll(keepingCapacity: true)
        continuousStart = nil
        continuousWaypoints.removeAll(keepingCapacity: true)
        airborneStart = nil
        airborneWaypoints.removeAll(keepingCapacity: true)
        airborneMovement = nil
        lastManholeTraversal = nil
        lastPulloutSwitchActivation = nil
        lastResetSwitchActivation = nil
        lastRewindTransaction = nil
    }

    func isValidSimulationStart() -> Bool {
        inBounds(player) && !isBlocked(player, in: level)
            && hasSupport(player, in: level)
    }


    /// Resolves one unambiguous reachable surface in the facing direction.
    var targetContact: BlockContact? {
        let row = level.height - 1 - player.elevation
        let targetColumn: Int
        let face: BlockContactFace

        switch player.facing {
        case .up:
            targetColumn = player.column
            face = .front

        case .left:
            targetColumn = player.column - 1
            face = .right

        case .right:
            targetColumn = player.column + 1
            face = .left

        case .down:
            return nil
        }

        guard let cell = level.cell(
            x: targetColumn,
            y: row
        ), cell.isOccupied else {
            return nil
        }

        if player.facing == .up {
            // Front grabs require standing one step ahead of the block.
            guard player.depth == Int(cell.pullDepth) + 1 else {
                return nil
            }
        } else {
            // Side grabs require an exposed side face.
            guard cell.pullDepth > 0,
                  player.depth >= 1,
                  player.depth <= Int(cell.pullDepth) else {
                return nil
            }
        }

        return BlockContact(
            cell: GridCellPosition(x: targetColumn, y: row),
            face: face,
            grabDirection: player.facing
        )
    }

    var targetBlock: (x: Int, y: Int)? {
        targetContact.map { ($0.cell.x, $0.cell.y) }
    }


    var targetPullDepth: UInt8? {
        guard let target = targetBlock else {
            return nil
        }

        return level.cell(
            x: target.x,
            y: target.y
        )?.pullDepth
    }
    
    
    /// Counts the blocks that would move with the current target.
    var targetGroupCount: Int {
        guard let target = targetBlock else {
            return 0
        }

        return level.connectedGroup(
            atX: target.x,
            y: target.y
        ).count
    }

    
    var canPull: Bool {
        if case .success = candidate(forPull: true) {
            return true
        }
        return false
    }

    var canPush: Bool {
        if case .success = candidate(forPull: false) {
            return true
        }
        return false
    }


    var facingLabel: String {
        switch player.facing {
        case .up: "Toward wall"
        case .down: "Away from wall"
        case .left: "Left"
        case .right: "Right"
        }
    }

    /// Every control method sends its actions here.
    
    /// Handles an action and saves its previous state when something changes.
    func handle(_ action: PlayerAction) {
        lastManholeTraversal = nil
        lastPulloutSwitchActivation = nil
        lastResetSwitchActivation = nil
        lastRewindTransaction = nil
        
        
        // After winning, only Undo and Reset remain available.
        if isComplete {
            switch action {
            case .undo, .reset, .releaseGrab:
                break

            default:
                statusText = "Level complete. Undo or Reset to play again."
                return
            }
        }

        
        let completedBefore = isComplete
        let before = Snapshot(
            level: level,
            player: player,
            moveCount: moveCount,
            reachedFlagByWalking: reachedFlagByWalking,
            grabbedTarget: grabbedTarget,
            event: GameActionEvent.placeholder(player: player),
            manholeTraversal: nil,
            pulloutSwitchActivation: nil,
            resetSwitchActivation: nil
        )
        let heldBeforeAction = isGrabbing

        switch action {
        case .move(let direction):
            if isGrabbing {
                moveWhileGrabbing(direction)
            } else {
                move(direction)
            }

        case .jump:
            if isGrabbing {
                statusText = "Release the block before jumping."
            } else {
                jump()
            }

        case .pull:
            changeBlock(pulling: true)

        case .push:
            changeBlock(pulling: false)

        case .grab:
            grab()

        case .releaseGrab:
            releaseGrab()

        case .undo:
            undo()
            return

        case .reset:
            reset()
            return
        }

        // Discrete compatibility actions intentionally return to exact grid
        // coordinates. Fractional ground motion is handled by the continuous
        // input transaction API below.
        player.synchronizePrecisePosition()

        // A raised flag is collected only by walking into its outermost
        // position from somewhere else. Jumping onto the supporting block,
        // landing on it, or standing behind the visible pole is not enough.
        if case .move = action,
           !heldBeforeAction,
           player.elevation == before.player.elevation,
           (player.column != before.player.column
                || player.depth != before.player.depth),
           let goal,
           goal.flagBlockCell(in: level) != nil,
           goal.isAtRaisedFlag(by: player, in: level) {
            reachedFlagByWalking = true
        }

        // Failed actions do not change the saved history.
        if level != before.level || player != before.player
            || grabbedTarget != before.grabbedTarget {
            if level != before.level
                || player.column != before.player.column
                || player.depth != before.player.depth
                || player.elevation != before.player.elevation {
                moveCount += 1
            }

            let event = makeActionEvent(
                action: action,
                beforeLevel: before.level,
                beforePlayer: before.player,
                beforeGrabbedTarget: before.grabbedTarget,
                completedBefore: completedBefore
            )
            undoStack.append(
                Snapshot(
                    level: before.level,
                    player: before.player,
                    moveCount: before.moveCount,
                    reachedFlagByWalking: before.reachedFlagByWalking,
                    grabbedTarget: before.grabbedTarget,
                    event: event,
                    manholeTraversal: lastManholeTraversal,
                    pulloutSwitchActivation: lastPulloutSwitchActivation,
                    resetSwitchActivation: lastResetSwitchActivation
                )
            )

            // Keep only the most recent 100 actions.
            if undoStack.count > Self.maxHistorySteps {
                undoStack.removeFirst()
            }
        }
        
        
        
        // Show the result after the action has been recorded.
        if isComplete {
            statusText = "Level complete! You reached the flag."
        }

    }

    func beginContinuousMovement() {
        guard continuousStart == nil, !isComplete else { return }
        lastManholeTraversal = nil
        lastPulloutSwitchActivation = nil
        lastResetSwitchActivation = nil
        lastRewindTransaction = nil
        let placeholder = GameActionEvent.placeholder(player: player)
        continuousStart = Snapshot(
            level: level,
            player: player,
            moveCount: moveCount,
            reachedFlagByWalking: reachedFlagByWalking,
            grabbedTarget: grabbedTarget,
            event: placeholder,
            manholeTraversal: nil,
            pulloutSwitchActivation: nil,
            resetSwitchActivation: nil
        )
        continuousWaypoints = [
            ActionWaypoint(player: player, pose: .walk, duration: 0)
        ]
        continuousElapsed = 0
        lastContinuousWaypointAt = 0
        continuousCellsEntered = 0
    }

    func updateContinuousMovement(
        _ input: DirectionalInput,
        deltaTime: TimeInterval
    ) {
        guard input.isActive, deltaTime > 0, !isComplete else { return }
        if continuousStart == nil { beginContinuousMovement() }

        if isGrabbing {
            grabAnalogClock += deltaTime
            guard grabAnalogClock - lastGrabAnalogStepAt
                    >= MovementInputRules.moveRepeatInterval,
                  let direction = input.nearestCardinal else { return }
            lastGrabAnalogStepAt = grabAnalogClock
            // Held block movement remains a deliberate grid-depth action.
            endContinuousMovement(cancelled: true)
            handle(.move(direction))
            return
        }

        let clampedTime = min(deltaTime, 0.10)
        let displacement = input.gridVelocity
            * Self.continuousWalkingSpeed * Float(clampedTime)
        let distance = simd_length(displacement)
        let steps = max(1, Int(ceil(distance / Self.maximumSimulationStep)))
        let substep = displacement / Float(steps)
        var moved = pushOutOfBlocks(height: Float(player.elevation))

        for _ in 0..<steps {
            let start = SIMD2<Float>(player.preciseColumn, player.preciseDepth)
            let full = start + substep
            let resolved: SIMD2<Float>
            if canOccupyContinuous(full, elevation: player.elevation) {
                resolved = full
            } else {
                let xOnly = start + [substep.x, 0]
                let depthOnly = start + [0, substep.y]
                if canOccupyContinuous(xOnly, elevation: player.elevation) {
                    resolved = xOnly
                } else if canOccupyContinuous(depthOnly, elevation: player.elevation) {
                    resolved = depthOnly
                } else {
                    resolved = start
                }
            }
            if simd_distance(start, resolved) > 0.0001 {
                player.preciseColumn = resolved.x
                player.preciseDepth = resolved.y
                moved = true
            }
        }

        let desiredAngle = input.facingAngle
        let rawDifference = desiredAngle - player.facingAngle
        let shortestDifference = atan2(sin(rawDifference), cos(rawDifference))
        let maximumTurn = Self.maximumTurningSpeed * Float(clampedTime)
        player.facingAngle += min(max(shortestDifference, -maximumTurn), maximumTurn)
        if let direction = input.nearestCardinal { player.facing = direction }
        let previousCell = (player.column, player.depth)
        player.column = Int(player.preciseColumn.rounded())
        player.depth = Int(player.preciseDepth.rounded())
        if previousCell != (player.column, player.depth) {
            continuousCellsEntered += 1
        }
        continuousElapsed += clampedTime

        if moved {
            statusText = "Walking freely."
            if continuousElapsed - lastContinuousWaypointAt >= 0.08 {
                continuousWaypoints.append(
                    ActionWaypoint(
                        player: player,
                        pose: .walk,
                        duration: continuousElapsed - lastContinuousWaypointAt
                    )
                )
                if continuousWaypoints.count > 18 {
                    continuousWaypoints.remove(at: 1)
                }
                lastContinuousWaypointAt = continuousElapsed
            }
            updateContinuousSupport(input: input)
            updateContinuousGoalAndGadgets()
        }
    }

    func endContinuousMovement(cancelled: Bool = false) {
        // A cancelled transaction is the internal hand-off before a held
        // block step; keep the throttle. A real release resets it.
        if !cancelled {
            lastGrabAnalogStepAt = -.infinity
            grabAnalogClock = 0
        }
        guard let before = continuousStart else { return }
        defer {
            continuousStart = nil
            continuousWaypoints = []
            continuousElapsed = 0
            lastContinuousWaypointAt = 0
            continuousCellsEntered = 0
        }
        guard !cancelled,
              simd_distance(
                SIMD2<Float>(before.player.preciseColumn, before.player.preciseDepth),
                SIMD2<Float>(player.preciseColumn, player.preciseDepth)
              ) > 0.001 else { return }

        if continuousWaypoints.last?.player != player {
            continuousWaypoints.append(
                ActionWaypoint(
                    player: player,
                    pose: .walk,
                    duration: max(0.01, continuousElapsed - lastContinuousWaypointAt)
                )
            )
        }
        moveCount += continuousCellsEntered
        let eventKind: GameActionKind = player.elevation < before.player.elevation
            ? .fall(player.facing) : .continuousWalk
        let blockChanges: [BlockDepthChange] = before.level.cells.indices.compactMap {
            index -> BlockDepthChange? in
            let old = before.level.cells[index]
            let new = level.cells[index]
            guard old.pullDepth != new.pullDepth else { return nil }
            return BlockDepthChange(
                cell: GridCellPosition(
                    x: index % before.level.width,
                    y: index / before.level.width
                ),
                before: old.pullDepth,
                after: new.pullDepth
            )
        }
        let gadget = lastPulloutSwitchActivation.map {
            GadgetActionMetadata.pulloutSwitch($0)
        }
        let event = GameActionEvent(
            kind: eventKind,
            beforePlayer: before.player,
            afterPlayer: player,
            beforeGrabbedTarget: before.grabbedTarget,
            afterGrabbedTarget: grabbedTarget,
            beforeContact: nil,
            afterContact: targetContact,
            forwardWaypoints: continuousWaypoints,
            blockChanges: blockChanges,
            gadget: gadget,
            movesSimultaneouslyWithBlocks: !blockChanges.isEmpty,
            completedBefore: false,
            completedAfter: isComplete
        )
        undoStack.append(
            Snapshot(
                level: before.level,
                player: before.player,
                moveCount: before.moveCount,
                reachedFlagByWalking: before.reachedFlagByWalking,
                grabbedTarget: before.grabbedTarget,
                event: event,
                manholeTraversal: nil,
                pulloutSwitchActivation: lastPulloutSwitchActivation,
                resetSwitchActivation: nil
            )
        )
        if undoStack.count > Self.maxHistorySteps { undoStack.removeFirst() }
    }

    private func canOccupyContinuous(
        _ position: SIMD2<Float>,
        elevation: Int
    ) -> Bool {
        let radius = Self.continuousCollisionRadius
        guard position.x >= radius - 0.5,
              position.x <= Float(level.width) - 0.5 - radius,
              position.y >= radius - 0.5,
              position.y <= Float(Self.maxPlayerDepth) + 0.5 - radius else {
            return false
        }

        let row = level.height - 1 - elevation
        guard row >= 0 else { return true }
        for column in 0..<level.width {
            guard let cell = level.cell(x: column, y: row), cell.isOccupied else {
                continue
            }
            let minimum = SIMD2<Float>(Float(column) - 0.5, -0.5)
            let maximum = SIMD2<Float>(
                Float(column) + 0.5,
                Float(cell.pullDepth) + 0.5
            )
            let closest = simd_clamp(position, minimum, maximum)
            if simd_distance(position, closest) < radius { return false }
        }

        if elevation > 0 && !hasContinuousSupport(position, elevation: elevation) {
            // Permit the step-off; support reconciliation immediately starts
            // the existing vertical fall from the closest deterministic cell.
            return true
        }
        return true
    }

    private func hasContinuousSupport(
        _ position: SIMD2<Float>,
        elevation: Int
    ) -> Bool {
        guard elevation > 0 else { return true }
        let row = level.height - elevation
        for column in 0..<level.width
        where abs(position.x - Float(column)) <= 0.5 {
            guard let cell = level.cell(x: column, y: row),
                  cell.isOccupied else { continue }
            if position.y >= -0.45
                && position.y <= Float(cell.pullDepth) + 0.45 {
                return true
            }
        }
        return false
    }

    private func updateContinuousSupport(input: DirectionalInput) {
        let position = SIMD2<Float>(player.preciseColumn, player.preciseDepth)
        guard player.elevation > 0,
              !hasContinuousSupport(position, elevation: player.elevation) else {
            return
        }
        guard let before = continuousStart else { return }
        // Cells walked before stepping off the ledge still count.
        moveCount += continuousCellsEntered
        continuousCellsEntered = 0
        airborneStart = before
        airborneWaypoints = continuousWaypoints
        airborneWaypoints.append(ActionWaypoint(
            player: player,
            pose: .fall,
            duration: max(0.01, continuousElapsed - lastContinuousWaypointAt)
        ))
        airborneMovement = AirborneMovement(
            launchPlayer: player,
            launchHeight: Float(player.elevation),
            launchedByJump: false,
            horizontalVelocity: input.gridVelocity * Self.airborneMaximumSpeed,
            verticalVelocity: 0,
            absoluteHeight: Float(player.elevation),
            phase: .descending,
            elapsed: continuousElapsed
        )
        lastAirborneWaypointAt = continuousElapsed
        continuousStart = nil
        continuousWaypoints = []
        continuousElapsed = 0
        statusText = "Falling."
    }

    private func updateContinuousGoalAndGadgets() {
        if let goal,
           let flagCell = goal.flagBlockCell(in: level),
           let support = level.cell(x: flagCell.x, y: flagCell.y),
           support.pullDepth > 0,
           player.elevation == goal.elevation {
            let flagPosition = SIMD2<Float>(
                Float(goal.column),
                Float(support.pullDepth)
            )
            let position = SIMD2<Float>(
                player.preciseColumn,
                player.preciseDepth
            )
            if simd_distance(position, flagPosition) <= 0.42 {
                reachedFlagByWalking = true
            }
        }
        if let pulloutSwitch = pulloutSwitch(at: player),
           let top = playerPosition(at: pulloutSwitch) {
            let position = SIMD2<Float>(
                player.preciseColumn,
                player.preciseDepth
            )
            let center = SIMD2<Float>(Float(top.column), Float(top.depth))
            guard simd_distance(position, center) <= 0.38 else { return }
            _ = activatePulloutSwitchIfPresent()
        }
    }

    @discardableResult
    func beginAirborneJump(input: DirectionalInput) -> Bool {
        guard airborneMovement == nil, continuousStart == nil,
              !isComplete, !isGrabbing else { return false }
        lastManholeTraversal = nil
        lastPulloutSwitchActivation = nil
        lastResetSwitchActivation = nil
        lastRewindTransaction = nil

        let before = Snapshot(
            level: level,
            player: player,
            moveCount: moveCount,
            reachedFlagByWalking: reachedFlagByWalking,
            grabbedTarget: grabbedTarget,
            event: GameActionEvent.placeholder(player: player),
            manholeTraversal: nil,
            pulloutSwitchActivation: nil,
            resetSwitchActivation: nil
        )
        airborneStart = before
        let launchDirection = input.gridVelocity
        let launchVelocity = launchDirection * Self.airborneMaximumSpeed
        airborneMovement = AirborneMovement(
            launchPlayer: player,
            launchHeight: Float(player.elevation),
            launchedByJump: true,
            horizontalVelocity: launchVelocity,
            verticalVelocity: Self.airborneLaunchVelocity,
            absoluteHeight: Float(player.elevation),
            phase: .rising,
            elapsed: 0
        )
        airborneWaypoints = [
            ActionWaypoint(player: player, pose: .jump, duration: 0)
        ]
        lastAirborneWaypointAt = 0
        statusText = input.isActive ? "Directional jump." : "Jumped in place."
        return true
    }

    /// Advances one deterministic airborne transaction. Returns true on landing.
    @discardableResult
    func updateAirborneMovement(
        input: DirectionalInput,
        deltaTime: TimeInterval
    ) -> Bool {
        guard var airborne = airborneMovement, deltaTime > 0 else { return false }
        let total = min(deltaTime, 0.05)
        let count = max(1, Int(ceil(total / Self.airborneMaximumSubstep)))
        let step = Float(total / Double(count))
        var landedElevation: Int?

        for _ in 0..<count {
            let desired = input.gridVelocity * Self.airborneMaximumSpeed
            let difference = desired - airborne.horizontalVelocity
            let maximumChange = Self.airborneAcceleration * step
            let length = simd_length(difference)
            if length > maximumChange, length > 0 {
                airborne.horizontalVelocity += difference / length * maximumChange
            } else {
                airborne.horizontalVelocity = desired
            }

            let currentPosition = SIMD2<Float>(
                player.preciseColumn, player.preciseDepth
            )
            let proposed = currentPosition + airborne.horizontalVelocity * step
            var resolved = resolveAirborneHorizontal(
                from: currentPosition,
                to: proposed,
                height: airborne.absoluteHeight
            )
            player.preciseColumn = resolved.x
            player.preciseDepth = resolved.y
            player.column = Int(resolved.x.rounded())
            player.depth = Int(resolved.y.rounded())

            if input.isActive {
                let desiredAngle = input.facingAngle
                let difference = atan2(
                    sin(desiredAngle - player.facingAngle),
                    cos(desiredAngle - player.facingAngle)
                )
                let turn = Self.maximumTurningSpeed * step
                player.facingAngle += min(max(difference, -turn), turn)
                if let direction = input.nearestCardinal { player.facing = direction }
            }

            let oldHeight = airborne.absoluteHeight
            airborne.verticalVelocity -= Self.airborneGravity * step
            var newHeight = oldHeight + airborne.verticalVelocity * step
            if airborne.verticalVelocity <= 0 { airborne.phase = .descending }

            if airborne.verticalVelocity > 0,
               airborneCollision(at: resolved, height: newHeight) {
                newHeight = oldHeight
                airborne.verticalVelocity = 0
                airborne.phase = .descending
            }

            // Falling past the edge of a block must not sink into it: slide
            // the character out sideways, the way modern platformers do.
            if airborne.verticalVelocity <= 0,
               airborneCollision(at: resolved, height: max(0, newHeight)),
               let free = nearestFreePosition(to: resolved, height: max(0, newHeight)) {
                resolved = free
                player.preciseColumn = free.x
                player.preciseDepth = free.y
                player.column = Int(free.x.rounded())
                player.depth = Int(free.y.rounded())
            }

            if airborne.phase == .descending,
               let surface = landingSurface(
                    at: resolved,
                    fromHeight: oldHeight,
                    toHeight: newHeight
               ) {
                airborne.absoluteHeight = Float(surface)
                landedElevation = surface
                break
            }
            airborne.absoluteHeight = max(0, newHeight)
            airborne.elapsed += Double(step)
        }

        airborneMovement = airborne
        if airborne.elapsed - lastAirborneWaypointAt >= 0.06 {
            airborneWaypoints.append(ActionWaypoint(
                player: player,
                pose: airborne.phase == .rising ? .jump : .fall,
                duration: airborne.elapsed - lastAirborneWaypointAt,
                // Waypoint offsets are scene distances (see ActionWaypoint);
                // the airborne height is in blocks.
                verticalOffset: airborne.verticalOffset * BoardRenderer.blockSize
            ))
            if airborneWaypoints.count > 24 { airborneWaypoints.remove(at: 1) }
            lastAirborneWaypointAt = airborne.elapsed
        }

        guard let landedElevation else { return false }
        finishAirborneMovement(at: landedElevation)
        return true
    }

    func cancelAirborneMovement(restoreLaunch: Bool) {
        guard let before = airborneStart else { return }
        if restoreLaunch {
            player = before.player
            level = before.level
            reachedFlagByWalking = before.reachedFlagByWalking
        }
        airborneMovement = nil
        airborneStart = nil
        airborneWaypoints = []
        lastAirborneWaypointAt = 0
    }

    private func resolveAirborneHorizontal(
        from start: SIMD2<Float>,
        to proposed: SIMD2<Float>,
        height: Float
    ) -> SIMD2<Float> {
        if canOccupyAirborne(proposed, height: height) { return proposed }
        let xOnly = SIMD2<Float>(proposed.x, start.y)
        if canOccupyAirborne(xOnly, height: height) { return xOnly }
        let depthOnly = SIMD2<Float>(start.x, proposed.y)
        if canOccupyAirborne(depthOnly, height: height) { return depthOnly }
        return start
    }

    private func canOccupyAirborne(
        _ position: SIMD2<Float>,
        height: Float
    ) -> Bool {
        let radius = Self.continuousCollisionRadius
        guard position.x >= radius - 0.5,
              position.x <= Float(level.width) - 0.5 - radius,
              position.y >= radius - 0.5,
              position.y <= Float(Self.maxPlayerDepth) + 0.5 - radius else {
            return false
        }
        return !airborneCollision(at: position, height: height)
    }

    private func airborneCollision(
        at position: SIMD2<Float>,
        height: Float
    ) -> Bool {
        let radius = Self.continuousCollisionRadius
        for row in 0..<level.height {
            let lower = Float(level.height - 1 - row)
            let upper = lower + 1
            let characterHeight: Float = 0.72
            guard height < upper - 0.04,
                  height + characterHeight > lower + 0.04 else { continue }
            for column in 0..<level.width {
                guard let cell = level.cell(x: column, y: row), cell.isOccupied else {
                    continue
                }
                let minimum = SIMD2<Float>(Float(column) - 0.5, -0.5)
                let maximum = SIMD2<Float>(
                    Float(column) + 0.5, Float(cell.pullDepth) + 0.5
                )
                if simd_distance(position, simd_clamp(position, minimum, maximum))
                    < radius { return true }
            }
        }
        return false
    }

    /// Moves the character to the closest free spot if its body overlaps a
    /// block. Returns true when it had to move. Getting stuck inside a block
    /// (for example after landing on a ledge's edge) is never permanent.
    @discardableResult
    func pushOutOfBlocks(height: Float) -> Bool {
        let position = SIMD2<Float>(player.preciseColumn, player.preciseDepth)
        guard !canOccupyAirborne(position, height: height),
              let free = nearestFreePosition(to: position, height: height),
              simd_distance(free, position) > 0.0001 else { return false }
        player.preciseColumn = free.x
        player.preciseDepth = free.y
        player.column = Int(free.x.rounded())
        player.depth = Int(free.y.rounded())
        return true
    }

    /// The closest position at `height` where the character's body touches
    /// no block. Tries pushing straight out of each overlapped block first,
    /// then widens the search ring by ring.
    func nearestFreePosition(
        to position: SIMD2<Float>,
        height: Float
    ) -> SIMD2<Float>? {
        if canOccupyAirborne(position, height: height) { return position }
        let radius = Self.continuousCollisionRadius + 0.01
        var candidates: [SIMD2<Float>] = []
        for (minimum, maximum) in overlappedBlockFootprints(at: position, height: height) {
            let left = minimum.x - radius, right = maximum.x + radius
            let back = minimum.y - radius, front = maximum.y + radius
            candidates += [
                [left, position.y], [right, position.y],
                [position.x, back], [position.x, front],
                [left, front], [right, front], [left, back], [right, back],
            ]
        }
        if let best = candidates
            .filter({ canOccupyAirborne($0, height: height) })
            .min(by: { simd_distance($0, position) < simd_distance($1, position) }) {
            return best
        }
        for ring in 1...40 {
            let distance = Float(ring) * 0.05
            var ringBest: SIMD2<Float>?
            for step in 0..<24 {
                let angle = Float(step) / 24 * 2 * .pi
                let point = position + SIMD2<Float>(cos(angle), sin(angle)) * distance
                if canOccupyAirborne(point, height: height) {
                    // Prefer stepping out toward the player (away from the wall).
                    if ringBest == nil || point.y > ringBest!.y { ringBest = point }
                }
            }
            if let ringBest { return ringBest }
        }
        return nil
    }

    private func overlappedBlockFootprints(
        at position: SIMD2<Float>,
        height: Float
    ) -> [(SIMD2<Float>, SIMD2<Float>)] {
        let radius = Self.continuousCollisionRadius
        var boxes: [(SIMD2<Float>, SIMD2<Float>)] = []
        for row in 0..<level.height {
            let lower = Float(level.height - 1 - row)
            let upper = lower + 1
            guard height < upper - 0.04, height + 0.72 > lower + 0.04 else { continue }
            for column in 0..<level.width {
                guard let cell = level.cell(x: column, y: row), cell.isOccupied else { continue }
                let minimum = SIMD2<Float>(Float(column) - 0.5, -0.5)
                let maximum = SIMD2<Float>(Float(column) + 0.5, Float(cell.pullDepth) + 0.5)
                if simd_distance(position, simd_clamp(position, minimum, maximum)) < radius {
                    boxes.append((minimum, maximum))
                }
            }
        }
        return boxes
    }

    private func landingSurface(
        at position: SIMD2<Float>,
        fromHeight: Float,
        toHeight: Float
    ) -> Int? {
        var surfaces = [0]
        for row in 0..<level.height {
            let surface = level.height - row
            guard Float(surface) <= fromHeight + 0.001,
                  Float(surface) >= toHeight - 0.001 else { continue }
            for column in 0..<level.width
            where abs(position.x - Float(column)) <= 0.5 {
                guard let cell = level.cell(x: column, y: row), cell.isOccupied,
                      position.y >= -0.45,
                      position.y <= Float(cell.pullDepth) + 0.45 else { continue }
                surfaces.append(surface)
            }
        }
        return surfaces.filter {
            Float($0) <= fromHeight + 0.001 && Float($0) >= toHeight - 0.001
        }.max()
    }

    private func finishAirborneMovement(at elevation: Int) {
        guard let before = airborneStart, let airborne = airborneMovement else { return }
        player.elevation = elevation
        _ = pushOutOfBlocks(height: Float(elevation))
        airborneMovement = nil
        _ = activatePulloutSwitchIfPresent()
        _ = activateResetSwitchAtCurrentPositionIfPresent()
        let finalWaypoint = ActionWaypoint(
            player: player,
            pose: airborne.launchedByJump ? .land : .fall,
            duration: max(0.01, airborne.elapsed - lastAirborneWaypointAt)
        )
        airborneWaypoints.append(finalWaypoint)
        if airborneWaypoints.count > 25 { airborneWaypoints.remove(at: 1) }
        // A jump is one move; dropping off a ledge is part of the walk.
        if airborne.launchedByJump { moveCount += 1 }
        let blockChanges: [BlockDepthChange] = before.level.cells.indices.compactMap {
            index -> BlockDepthChange? in
            let old = before.level.cells[index]
            let new = level.cells[index]
            guard old.pullDepth != new.pullDepth else { return nil }
            return BlockDepthChange(
                cell: GridCellPosition(
                    x: index % before.level.width,
                    y: index / before.level.width
                ),
                before: old.pullDepth,
                after: new.pullDepth
            )
        }
        let event = GameActionEvent(
            kind: airborne.launchedByJump ? .airborneJump : .airborneFall,
            beforePlayer: before.player,
            afterPlayer: player,
            beforeGrabbedTarget: before.grabbedTarget,
            afterGrabbedTarget: grabbedTarget,
            beforeContact: nil,
            afterContact: targetContact,
            forwardWaypoints: airborneWaypoints,
            blockChanges: blockChanges,
            gadget: lastPulloutSwitchActivation.map {
                GadgetActionMetadata.pulloutSwitch($0)
            } ?? lastResetSwitchActivation.map {
                GadgetActionMetadata.resetSwitch($0)
            },
            movesSimultaneouslyWithBlocks: lastPulloutSwitchActivation != nil
                || lastResetSwitchActivation != nil,
            completedBefore: false,
            completedAfter: isComplete
        )
        undoStack.append(Snapshot(
            level: before.level,
            player: before.player,
            moveCount: before.moveCount,
            reachedFlagByWalking: before.reachedFlagByWalking,
            grabbedTarget: before.grabbedTarget,
            event: event,
            manholeTraversal: nil,
            pulloutSwitchActivation: lastPulloutSwitchActivation,
            resetSwitchActivation: lastResetSwitchActivation
        ))
        if undoStack.count > Self.maxHistorySteps { undoStack.removeFirst() }
        airborneStart = nil
        airborneWaypoints = []
        lastAirborneWaypointAt = 0
        statusText = "Landed."
    }

    private func activateResetSwitchAtCurrentPositionIfPresent() -> Bool {
        guard player.elevation == 0,
              let resetSwitch = level.resetSwitches.first(where: {
                  $0.column == player.column && $0.depth == player.depth
              }) else { return false }
        let start = player
        var affected: [GridCellPosition] = []
        for y in 0..<level.height {
            for x in 0..<level.width {
                guard var cell = level.cell(x: x, y: y), cell.isOccupied,
                      cell.pullDepth > 0 else { continue }
                affected.append(GridCellPosition(x: x, y: y))
                cell.pullDepth = 0
                level.setCell(x: x, y: y, cell: cell)
            }
        }
        lastResetSwitchActivation = ResetSwitchActivation(
            resetSwitch: resetSwitch,
            affectedCells: affected,
            start: start,
            end: player
        )
        return true
    }

    /// Restores the game state from before the last recorded action.
    @discardableResult
    func rewindOne() -> RewindTransaction? {
        guard let previous = undoStack.popLast() else {
            statusText = "Nothing to undo."
            lastRewindTransaction = nil
            return nil
        }

        let currentPlayer = player
        level = previous.level
        player = previous.player
        moveCount = previous.moveCount
        reachedFlagByWalking = previous.reachedFlagByWalking
        grabbedTarget = previous.grabbedTarget
        if let traversal = previous.manholeTraversal {
            lastManholeTraversal = ManholeTraversal(
                source: traversal.destination,
                destination: traversal.source,
                start: currentPlayer,
                end: previous.player
            )
        } else {
            lastManholeTraversal = nil
        }
        if let activation = previous.pulloutSwitchActivation {
            lastPulloutSwitchActivation = PulloutSwitchActivation(
                pulloutSwitch: activation.pulloutSwitch,
                affectedCells: activation.affectedCells,
                start: currentPlayer,
                end: previous.player
            )
        } else {
            lastPulloutSwitchActivation = nil
        }
        if let activation = previous.resetSwitchActivation {
            lastResetSwitchActivation = ResetSwitchActivation(
                resetSwitch: activation.resetSwitch,
                affectedCells: activation.affectedCells,
                start: currentPlayer,
                end: previous.player
            )
        } else {
            lastResetSwitchActivation = nil
        }
        let transaction = RewindTransaction(
            event: previous.event,
            restoredLevel: previous.level,
            restoredPlayer: previous.player,
            restoredMoveCount: previous.moveCount
        )
        lastRewindTransaction = transaction
        statusText = "Undid the last action."
        return transaction
    }

    /// Compatibility entry point for PlayerAction-based callers and tests.
    private func undo() {
        _ = rewindOne()
    }

    
    /// Restores the starting state of the current level.
    private func reset() {
        airborneMovement = nil
        airborneStart = nil
        airborneWaypoints = []
        continuousStart = nil
        continuousWaypoints = []
        level = initialLevel
        player = initialPlayer
        moveCount = 0
        grabbedTarget = nil
        reachedFlagByWalking = false
        lastManholeTraversal = nil
        lastPulloutSwitchActivation = nil
        lastResetSwitchActivation = nil
        lastRewindTransaction = nil

        undoStack.removeAll()
        statusText = "Level restarted."
    }

    private func makeActionEvent(
        action: PlayerAction,
        beforeLevel: Level,
        beforePlayer: PlayerState,
        beforeGrabbedTarget: GridCellPosition?,
        completedBefore: Bool
    ) -> GameActionEvent {
        let changedPosition = beforePlayer.column != player.column
            || beforePlayer.depth != player.depth
            || beforePlayer.elevation != player.elevation
        let gadget: GadgetActionMetadata?
        let kind: GameActionKind

        if let traversal = lastManholeTraversal {
            gadget = .manhole(traversal)
            kind = .manhole
        } else if let activation = lastResetSwitchActivation {
            gadget = .resetSwitch(activation)
            kind = .resetSwitch
        } else if let activation = lastPulloutSwitchActivation {
            gadget = .pulloutSwitch(activation)
            kind = .pulloutSwitch
        } else {
            gadget = nil
            switch action {
            case .move(let direction):
                if beforeGrabbedTarget != nil && beforeLevel != level {
                    kind = direction == .up ? .push : .pull
                } else if player.elevation < beforePlayer.elevation {
                    kind = .fall(direction)
                } else if changedPosition {
                    kind = .walk(direction)
                } else {
                    kind = .turn(direction)
                }
            case .jump: kind = .jump
            case .grab: kind = .grab
            case .releaseGrab: kind = .releaseGrab
            case .pull: kind = .pull
            case .push: kind = .push
            case .undo, .reset: kind = .turn(beforePlayer.facing)
            }
        }

        let pose: CharacterPose
        switch kind {
        case .walk, .continuousWalk, .turn: pose = .walk
        case .jump, .airborneJump: pose = .jump
        case .airborneFall: pose = .fall
        case .fall: pose = .fall
        case .grab: pose = .grab
        case .releaseGrab: pose = .idle
        case .push: pose = .push
        case .pull: pose = .pull
        case .manhole: pose = .enterManhole
        case .pulloutSwitch: pose = changedPosition ? .jump : .idle
        case .resetSwitch: pose = .jump
        }

        var waypoints = [ActionWaypoint(
            player: beforePlayer,
            pose: pose,
            duration: 0
        )]
        if case .fall = kind {
            var ledge = player
            ledge.elevation = beforePlayer.elevation
            waypoints.append(ActionWaypoint(
                player: ledge,
                pose: .walk,
                duration: CharacterActor.movementDuration(for: .walk)
            ))
            waypoints.append(ActionWaypoint(
                player: player,
                pose: .fall,
                duration: CharacterActor.movementDuration(
                    for: .fall,
                    distance: simd_distance(
                        BoardRenderer.playerPosition(for: ledge, in: level),
                        BoardRenderer.playerPosition(for: player, in: level)
                    )
                )
            ))
        } else if kind == .jump || kind == .resetSwitch
            || (kind == .pulloutSwitch && action.isJump) {
            waypoints.append(ActionWaypoint(
                player: beforePlayer,
                pose: .jump,
                duration: 0.11,
                verticalOffset: 0.04
            ))
            waypoints.append(ActionWaypoint(
                player: player,
                pose: .land,
                duration: 0.11
            ))
        } else if kind == .manhole {
            waypoints.append(ActionWaypoint(
                player: player,
                pose: .emergeManhole,
                duration: 0.66
            ))
        } else {
            let duration: TimeInterval = switch kind {
            case .push, .pull: 0.25
            default: CharacterActor.movementDuration(for: pose)
            }
            waypoints.append(ActionWaypoint(
                player: player,
                pose: pose,
                duration: duration
            ))
        }

        let blockChanges: [BlockDepthChange] = beforeLevel.cells.indices.compactMap {
            index -> BlockDepthChange? in
            let old = beforeLevel.cells[index]
            let new = level.cells[index]
            guard old.pullDepth != new.pullDepth else { return nil }
            return BlockDepthChange(
                cell: GridCellPosition(
                    x: index % beforeLevel.width,
                    y: index / beforeLevel.width
                ),
                before: old.pullDepth,
                after: new.pullDepth
            )
        }

        return GameActionEvent(
            kind: kind,
            beforePlayer: beforePlayer,
            afterPlayer: player,
            beforeGrabbedTarget: beforeGrabbedTarget,
            afterGrabbedTarget: grabbedTarget,
            beforeContact: contact(
                for: beforeGrabbedTarget,
                facing: beforePlayer.facing
            ),
            afterContact: contact(
                for: grabbedTarget,
                facing: player.facing
            ),
            forwardWaypoints: waypoints,
            blockChanges: blockChanges,
            gadget: gadget,
            movesSimultaneouslyWithBlocks: !blockChanges.isEmpty,
            completedBefore: completedBefore,
            completedAfter: isComplete
        )
    }

    private func contact(
        for target: GridCellPosition?,
        facing: GridDirection
    ) -> BlockContact? {
        guard let target else { return nil }
        let face: BlockContactFace
        switch facing {
        case .up: face = .front
        case .left: face = .right
        case .right: face = .left
        case .down: return nil
        }
        return BlockContact(cell: target, face: face, grabDirection: facing)
    }



    /// Grabbing locks a reachable face until the player lets go.
    private func grab() {
        guard canGrab, let target = targetBlock else {
            statusText = "Move into reach of a block before grabbing."
            return
        }

        grabbedTarget = GridCellPosition(x: target.x, y: target.y)
        let blockWord = targetGroupCount == 1 ? "block" : "blocks"
        statusText = "Grabbed \(targetGroupCount) \(blockWord). Toward wall: push. Away: pull."
    }

    private func releaseGrab() {
        guard isGrabbing else {
            statusText = "You are not holding a block."
            return
        }

        grabbedTarget = nil
        statusText = "Released the block."
    }

    /// While holding a block, inward/outward movement changes its depth.
    /// Sideways movement waits until the player releases the grip.
    private func moveWhileGrabbing(_ direction: GridDirection) {
        guard let grabbedTarget,
              let target = targetBlock,
              GridCellPosition(x: target.x, y: target.y) == grabbedTarget else {
            self.grabbedTarget = nil
            statusText = "Grip released: the block is no longer in reach."
            return
        }

        switch direction {
        case .up:
            changeBlock(pulling: false)
        case .down:
            changeBlock(pulling: true)
        case .left, .right:
            statusText = "Release the block before moving sideways."
        }
    }

    /// Calculates one grid step in the chosen direction.
    private func stepped(
        from position: PlayerState,
        toward direction: GridDirection
    ) -> PlayerState {
        var next = position

        switch direction {
        case .up:
            next.depth -= 1
        case .down:
            next.depth += 1
        case .left:
            next.column -= 1
        case .right:
            next.column += 1
        }

        return next
    }

    private func inBounds(_ position: PlayerState) -> Bool {
        (0..<level.width).contains(position.column)
            && (0...Self.maxPlayerDepth).contains(position.depth)
            && (0...level.height).contains(position.elevation)
    }

    /// Checks whether a block occupies the player's grid space.
    private func isBlocked(
        _ position: PlayerState,
        in board: Level
    ) -> Bool {
        let row = board.height - 1 - position.elevation

        guard let cell = board.cell(
            x: position.column,
            y: row
        ),
        cell.isOccupied else {
            return false
        }

        return position.depth <= Int(cell.pullDepth)
    }

    /// A block beneath the player can act as a platform.
    private func hasSupport(
        _ position: PlayerState,
        in board: Level
    ) -> Bool {
        // Ground level always has a floor.
        if position.elevation == 0 {
            return true
        }

        let rowBelow = board.height - position.elevation

        guard let cell = board.cell(
            x: position.column,
            y: rowBelow
        ),
        cell.isOccupied else {
            return false
        }

        return position.depth <= Int(cell.pullDepth)
    }

    /// Finds the highest safe surface below the player.
    private func landingHeight(
        for position: PlayerState,
        in board: Level
    ) -> Int? {
        for height in stride(
            from: position.elevation,
            through: 0,
            by: -1
        ) {
            var candidate = position
            candidate.elevation = height

            if !isBlocked(candidate, in: board)
                && hasSupport(candidate, in: board) {
                return height
            }
        }

        return nil
    }

    /// Walks one step, then applies gravity if support is lost.
    private func move(_ direction: GridDirection) {
        player.facing = direction

        var next = stepped(
            from: player,
            toward: direction
        )

        guard inBounds(next) else {
            statusText = "You reached the edge of the test area."
            return
        }

        guard !isBlocked(next, in: level) else {
            statusText = "A block is in the way."
            return
        }

        guard let landed = landingHeight(
            for: next,
            in: level
        ) else {
            statusText = "There is no safe place to move."
            return
        }

        let fell = landed < player.elevation

        next.elevation = landed
        player = next

        if activatePulloutSwitchIfPresent() {
            return
        }

        statusText = fell
            ? "You fell to a lower surface."
            : "Moved one grid step."
    }

    /// Jumps forward and up one step onto a reachable ledge.
    private func jump() {
        if activateResetSwitchIfPresent() {
            return
        }
        if traverseManholeIfPossible() {
            return
        }

        var next = stepped(
            from: player,
            toward: player.facing
        )

        next.elevation += 1

        // Same headroom rule as the free jump: a block directly overhead
        // stops the character from rising.
        var overhead = player
        overhead.elevation += 1
        guard !isBlocked(overhead, in: level) else {
            statusText = "Not enough headroom to jump."
            return
        }

        guard inBounds(next),
              !isBlocked(next, in: level),
              hasSupport(next, in: level) else {
            statusText = "No reachable ledge in that direction."
            return
        }

        player = next
        if !activatePulloutSwitchIfPresent() {
            statusText = "Jumped onto a ledge."
        }
    }

    /// Reset switches are floor gadgets. Jumping onto one moves the character
    /// onto the switch and retracts every occupied block to depth zero. This is
    /// intentionally different from the Reset button, which restores the full
    /// authored starting state and clears history.
    private func activateResetSwitchIfPresent() -> Bool {
        guard player.elevation == 0 else { return false }
        var landing = stepped(from: player, toward: player.facing)
        landing.elevation = 0
        guard inBounds(landing),
              let resetSwitch = level.resetSwitches.first(where: {
                  $0.column == landing.column && $0.depth == landing.depth
              }),
              !isBlocked(landing, in: level) else { return false }

        let start = player
        var affected: [GridCellPosition] = []
        for y in 0..<level.height {
            for x in 0..<level.width {
                guard var cell = level.cell(x: x, y: y),
                      cell.isOccupied,
                      cell.pullDepth > 0 else { continue }
                affected.append(GridCellPosition(x: x, y: y))
                cell.pullDepth = 0
                level.setCell(x: x, y: y, cell: cell)
            }
        }

        player = landing
        grabbedTarget = nil
        lastResetSwitchActivation = ResetSwitchActivation(
            resetSwitch: resetSwitch,
            affectedCells: affected,
            start: start,
            end: landing
        )
        statusText = affected.isEmpty
            ? "The blocks are already fully retracted."
            : "Reset switch activated. All blocks retracted."
        return true
    }

    /// A top-side switch is pressed by landing on it. Every matching color is
    /// extended as one atomic board change, including disconnected groups.
    @discardableResult
    private func activatePulloutSwitchIfPresent() -> Bool {
        guard let pulloutSwitch = pulloutSwitch(at: player) else { return false }
        guard isPulloutSwitchExposed(pulloutSwitch) else {
            statusText = "Pull the switch block out before using it."
            return true
        }

        let targets = level.cells.indices.compactMap { index -> GridCellPosition? in
            let cell = level.cells[index]
            guard cell.isOccupied,
                  cell.colorIndex == pulloutSwitch.colorIndex,
                  cell.pullDepth < Self.maxPullDepth else { return nil }
            return GridCellPosition(x: index % level.width, y: index / level.width)
        }
        guard !targets.isEmpty else {
            statusText = "The matching blocks are already fully extended."
            return true
        }

        var nextLevel = level
        for target in targets {
            guard var cell = nextLevel.cell(x: target.x, y: target.y) else {
                statusText = "The switch has an invalid target."
                return true
            }
            cell.pullDepth = Self.maxPullDepth
            nextLevel.setCell(x: target.x, y: target.y, cell: cell)
        }

        let landing = player
        var nextPlayer = player
        if player.elevation > 0 {
            let support = GridCellPosition(
                x: player.column,
                y: level.height - player.elevation
            )
            if targets.contains(support) {
                nextPlayer.depth = Int(Self.maxPullDepth)
            }
        }
        if nextPlayer.column != player.column || nextPlayer.depth != player.depth {
            nextPlayer.synchronizePrecisePosition()
        }

        guard inBounds(nextPlayer),
              !isBlocked(nextPlayer, in: nextLevel),
              hasSupport(nextPlayer, in: nextLevel) else {
            statusText = "The matching blocks cannot extend safely."
            return true
        }

        level = nextLevel
        player = nextPlayer
        lastPulloutSwitchActivation = PulloutSwitchActivation(
            pulloutSwitch: pulloutSwitch,
            affectedCells: targets,
            start: landing,
            end: nextPlayer
        )
        statusText = "The matching blocks pulled all the way out."
        return true
    }

    private func pulloutSwitch(at position: PlayerState) -> PulloutSwitch? {
        level.pulloutSwitches.first { pulloutSwitch in
            guard let top = playerPosition(at: pulloutSwitch) else { return false }
            return top.column == position.column
                && top.depth == position.depth
                && top.elevation == position.elevation
        }
    }

    func isPulloutSwitchExposed(_ pulloutSwitch: PulloutSwitch) -> Bool {
        guard let support = level.cell(
            x: pulloutSwitch.column, y: pulloutSwitch.row
        ), support.isOccupied, support.pullDepth > 0 else { return false }
        guard pulloutSwitch.row > 0,
              let above = level.cell(
                x: pulloutSwitch.column, y: pulloutSwitch.row - 1
              ), above.isOccupied else { return true }
        return above.pullDepth < support.pullDepth
    }

    func playerPosition(at pulloutSwitch: PulloutSwitch) -> PlayerState? {
        guard let support = level.cell(
            x: pulloutSwitch.column, y: pulloutSwitch.row
        ), support.isOccupied else { return nil }
        return PlayerState(
            column: pulloutSwitch.column,
            depth: Int(support.pullDepth),
            elevation: level.height - pulloutSwitch.row,
            facing: .up
        )
    }

    /// The original top-side gadget is entered with Jump. Both lids must be
    /// exposed, and each color must identify exactly one unambiguous pair.
    @discardableResult
    private func traverseManholeIfPossible() -> Bool {
        guard let source = manhole(at: player) else { return false }

        let matches = level.manholes.filter {
            $0.colorIndex == source.colorIndex && $0.id != source.id
        }
        guard matches.count == 1 else {
            statusText = "This manhole has no valid matching partner."
            return true
        }

        let destination = matches[0]
        guard isManholeExposed(source), isManholeExposed(destination) else {
            statusText = "The matching manhole lids are blocked."
            return true
        }

        guard let end = playerPosition(at: destination),
              inBounds(end), !isBlocked(end, in: level),
              hasSupport(end, in: level) else {
            statusText = "The matching manhole exit is occupied."
            return true
        }

        let start = player
        player = end
        player.facing = start.facing
        lastManholeTraversal = ManholeTraversal(
            source: source, destination: destination,
            start: start, end: player
        )
        statusText = "Traveled through the matching manhole."
        return true
    }

    private func manhole(at position: PlayerState) -> Manhole? {
        level.manholes.first { manhole in
            guard let opening = playerPosition(at: manhole) else { return false }
            return opening.column == position.column
                && opening.depth == position.depth
                && opening.elevation == position.elevation
        }
    }

    func isManholeExposed(_ manhole: Manhole) -> Bool {
        guard let support = level.cell(x: manhole.column, y: manhole.row),
              support.isOccupied,
              support.pullDepth > 0 else { return false }

        guard manhole.row > 0,
              let above = level.cell(x: manhole.column, y: manhole.row - 1),
              above.isOccupied else { return true }
        return above.pullDepth < support.pullDepth
    }

    func playerPosition(at manhole: Manhole) -> PlayerState? {
        guard let support = level.cell(x: manhole.column, y: manhole.row),
              support.isOccupied else { return nil }
        return PlayerState(
            column: manhole.column,
            depth: Int(support.pullDepth),
            elevation: level.height - manhole.row,
            facing: .up
        )
    }

    
    
    /// Checks the entire group before changing the board or player's position.
    /// The same result drives button availability and clear failure messages.
    private func candidate(
        forPull pulling: Bool
    ) -> Result<BlockMoveCandidate, BlockMoveFailure> {
        guard let target = targetBlock,
              let targetCell = level.cell(x: target.x, y: target.y) else {
            return .failure(.noTarget)
        }

        let group = level.connectedGroup(atX: target.x, y: target.y)
        guard !group.isEmpty else {
            return .failure(.noTarget)
        }

        guard hasSupport(player, in: level) else {
            return .failure(.noFooting)
        }

        guard !isBlocked(player, in: level) else {
            return .failure(.playerObstructed)
        }

        guard group.allSatisfy({ position in
            level.cell(x: position.x, y: position.y)?.pullDepth
                == targetCell.pullDepth
        }) else {
            return .failure(.groupDepthMismatch)
        }

        // A vertical connected shape might include the current foothold.
        // Moving that shape manually would move the surface under the player.
        if player.elevation > 0 {
            let supportCell = GridCellPosition(
                x: player.column,
                y: level.height - player.elevation
            )
            if group.contains(supportCell) {
                return .failure(.supportingGroup)
            }
        }

        let newDepth = Int(targetCell.pullDepth) + (pulling ? 1 : -1)
        guard (0...Int(Self.maxPullDepth)).contains(newDepth) else {
            return .failure(pulling ? .fullyExtended : .fullyRetracted)
        }

        var nextLevel = level
        for position in group {
            guard var block = nextLevel.cell(
                x: position.x,
                y: position.y
            ) else {
                return .failure(.noTarget)
            }

            block.pullDepth = UInt8(newDepth)
            nextLevel.setCell(x: position.x, y: position.y, cell: block)
        }

        var nextPlayer = player
        nextPlayer.depth += pulling ? 1 : -1

        guard inBounds(nextPlayer) else {
            return .failure(.outOfBounds)
        }

        guard !isBlocked(nextPlayer, in: nextLevel) else {
            return .failure(.clearanceBlocked)
        }

        guard hasSupport(nextPlayer, in: nextLevel) else {
            return .failure(.wouldLoseFooting)
        }

        return .success(
            BlockMoveCandidate(
                level: nextLevel,
                player: nextPlayer,
                groupCount: group.count
            )
        )
    }

    /// Moves the whole group at once, or reports exactly why it cannot move.
    private func changeBlock(pulling: Bool) {
        switch candidate(forPull: pulling) {
        case .failure(let reason):
            statusText = reason.message

        case .success(let next):
            level = next.level
            player = next.player

            let action = pulling ? "Pulled" : "Pushed"
            let blockWord = next.groupCount == 1 ? "block" : "blocks"
            statusText = "\(action) \(next.groupCount) \(blockWord) one step."

            // A side grip cannot remain attached once the face is flush.
            if let grabbedTarget {
                let currentTarget = targetBlock.map {
                    GridCellPosition(x: $0.x, y: $0.y)
                }
                if currentTarget != grabbedTarget {
                    self.grabbedTarget = nil
                    statusText += " Grip released."
                }
            }
        }
    }


    /// Builds the original 5 by 5 test wall.
    private static func makePrototypeLevel() -> Level {
        var level = Level(width: 5, height: 5)

        for y in 0..<level.height {
            for x in 0..<level.width {
                let color = UInt8((x + y) % 4 + 1)

                level.setCell(
                    x: x,
                    y: y,
                    cell: .block(colorIndex: color)
                )
            }
        }

        level.setCell(
            x: 2,
            y: 2,
            cell: .block(
                colorIndex: 2,
                pullDepth: 1
            )
        )
        
        
        
        // Two connected red blocks for the grouping tests.
        level.setCell(
            x: 0,
            y: 4,
            cell: .block(colorIndex: 1)
        )

        level.setCell(
            x: 1,
            y: 4,
            cell: .block(colorIndex: 1)
        )

        // Separate nearby colors so the old tests remain independent.
        level.setCell(
            x: 1,
            y: 3,
            cell: .block(colorIndex: 0)
        )

        level.setCell(
            x: 2,
            y: 3,
            cell: .block(colorIndex: 4)
        )

        level.setCell(
            x: 3,
            y: 3,
            cell: .block(colorIndex: 0)
        )



        return level
    }
    
    
    /// Creates our first short climbing puzzle.
    static func firstPlayableLevel() -> GameState {
        var board = Level(width: 5, height: 2)

        for y in 0..<board.height {
            for x in 0..<board.width {
                let color = UInt8((x + y) % 4 + 1)

                board.setCell(
                    x: x,
                    y: y,
                    cell: .block(colorIndex: color)
                )
            }
        }

        let start = PlayerState(
            column: 2,
            depth: 2,
            elevation: 0,
            facing: .up
        )

        // The goal sits above the upper center block.
        let goal = LevelGoal(
            column: 2,
            depth: 1,
            elevation: 2
        )

        return GameState(
            level: board,
            start: start,
            goal: goal
        )
    }

    
    
}
