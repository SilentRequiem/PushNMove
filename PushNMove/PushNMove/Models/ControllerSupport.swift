import Foundation
import GameController
import Observation

struct ControllerVector: Equatable, Sendable {
    var x: Double
    var y: Double

    static let zero = ControllerVector(x: 0, y: 0)

    var magnitude: Double {
        sqrt(x * x + y * y)
    }
}

struct ControllerInputSnapshot: Equatable, Sendable {
    var leftStick = ControllerVector.zero
    var dpad = ControllerVector.zero
    var rightStick = ControllerVector.zero
    var jumpPressed = false
    var grabPressed = false
    var interactionPressed = false
    var undoPressed = false
    var rewindPressed = false
    var pausePressed = false
    var hintPressed = false
    var cameraCyclePressed = false
}

enum ControllerAction: Equatable, Sendable {
    case move(ControllerVector)
    case jump
    case grab
    case releaseGrab
    case interact
    case undo
    case rewind(Bool)
    case pause
    case hint
    case adjustCamera(ControllerVector)
    case cycleCamera
}

enum ControllerInputSource: String, CaseIterable, Sendable {
    case touch
    case controller
}

enum ControllerInputArbitrator {
    static func accepts(_ source: ControllerInputSource, while active: ControllerInputSource?) -> Bool {
        active == nil || active == source
    }
}

struct ControllerInputMapper: Sendable {
    let deadZone: Double
    let sensitivity: Double

    init(deadZone: Double = 0.25, sensitivity: Double = 1.0) {
        self.deadZone = min(max(deadZone, 0.05), 0.45)
        self.sensitivity = min(max(sensitivity, 0.6), 1.6)
    }

    func normalized(_ vector: ControllerVector) -> ControllerVector {
        let magnitude = vector.magnitude
        guard magnitude > deadZone else { return .zero }
        let normalizedMagnitude = min((magnitude - deadZone) / (1 - deadZone), 1)
        let directionX = vector.x / max(magnitude, 0.0001)
        let directionY = vector.y / max(magnitude, 0.0001)
        let scaledMagnitude = min(normalizedMagnitude * sensitivity, 1)
        return ControllerVector(x: directionX * scaledMagnitude, y: directionY * scaledMagnitude)
    }

    func actions(from snapshot: ControllerInputSnapshot) -> [ControllerAction] {
        var actions: [ControllerAction] = []
        let movement = normalized(snapshot.leftStick.magnitude >= deadZone ? snapshot.leftStick : snapshot.dpad)
        if movement != .zero {
            actions.append(.move(movement))
        }
        let camera = normalized(snapshot.rightStick)
        if camera != .zero {
            actions.append(.adjustCamera(camera))
        }
        if snapshot.jumpPressed { actions.append(.jump) }
        if snapshot.grabPressed { actions.append(.grab) }
        if snapshot.interactionPressed { actions.append(.interact) }
        if snapshot.undoPressed {
            actions.append(.undo)
            actions.append(.rewind(true))
        }
        if snapshot.rewindPressed && !snapshot.undoPressed { actions.append(.rewind(true)) }
        if snapshot.pausePressed { actions.append(.pause) }
        if snapshot.hintPressed { actions.append(.hint) }
        if snapshot.cameraCyclePressed { actions.append(.cycleCamera) }
        return actions
    }
}

/// Converts sampled controller state into gameplay events without repeating
/// edge-triggered actions every polling tick.
struct ControllerGameplayInterpreter: Sendable {
    private var previous = ControllerInputSnapshot()

    mutating func actions(
        from snapshot: ControllerInputSnapshot,
        using mapper: ControllerInputMapper
    ) -> [ControllerAction] {
        let movement = mapper.normalized(
            snapshot.leftStick.magnitude >= mapper.deadZone
                ? snapshot.leftStick : snapshot.dpad
        )
        let previousMovement = mapper.normalized(
            previous.leftStick.magnitude >= mapper.deadZone
                ? previous.leftStick : previous.dpad
        )
        var events: [ControllerAction] = []
        if movement != .zero {
            events.append(.move(movement))
        } else if previousMovement != .zero {
            events.append(.move(.zero))
        }

        let camera = mapper.normalized(snapshot.rightStick)
        if camera != .zero { events.append(.adjustCamera(camera)) }
        if snapshot.jumpPressed && !previous.jumpPressed { events.append(.jump) }
        if snapshot.grabPressed && !previous.grabPressed { events.append(.grab) }
        if !snapshot.grabPressed && previous.grabPressed { events.append(.releaseGrab) }
        if snapshot.interactionPressed && !previous.interactionPressed { events.append(.interact) }
        if snapshot.undoPressed && !previous.undoPressed { events.append(.undo) }
        if snapshot.undoPressed != previous.undoPressed {
            events.append(.rewind(snapshot.undoPressed))
        }
        if snapshot.pausePressed && !previous.pausePressed { events.append(.pause) }
        if snapshot.hintPressed && !previous.hintPressed { events.append(.hint) }
        if snapshot.cameraCyclePressed && !previous.cameraCyclePressed { events.append(.cycleCamera) }
        previous = snapshot
        return events
    }

    mutating func reset() {
        previous = ControllerInputSnapshot()
    }
}

@Observable
final class ControllerManager {
    private(set) var activeControllerName: String?
    private(set) var profileName: String?
    private(set) var isConnected = false
    private(set) var latestSnapshot = ControllerInputSnapshot()

    private var activeController: GCController?
    private var observers: [NSObjectProtocol] = []

    init() {
        observers = [
            NotificationCenter.default.addObserver(
                forName: .GCControllerDidConnect,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let controller = notification.object as? GCController else { return }
                self?.connect(controller)
            },
            NotificationCenter.default.addObserver(
                forName: .GCControllerDidDisconnect,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let controller = notification.object as? GCController else { return }
                self?.disconnect(controller)
            }
        ]
        refresh()
    }

    func stopMonitoring() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    func refresh() {
        if let controller = GCController.controllers().first(where: { $0.extendedGamepad != nil }) {
            connect(controller)
        } else {
            clearConnection()
        }
    }

    func readSnapshot(using mapper: ControllerInputMapper) -> ControllerInputSnapshot? {
        guard let gamepad = activeController?.extendedGamepad else { return nil }
        let snapshot = ControllerInputSnapshot(
            leftStick: ControllerVector(
                x: Double(gamepad.leftThumbstick.xAxis.value),
                y: Double(gamepad.leftThumbstick.yAxis.value)
            ),
            dpad: ControllerVector(
                x: Double(gamepad.dpad.xAxis.value),
                y: Double(gamepad.dpad.yAxis.value)
            ),
            rightStick: ControllerVector(
                x: Double(gamepad.rightThumbstick.xAxis.value),
                y: Double(gamepad.rightThumbstick.yAxis.value)
            ),
            jumpPressed: gamepad.buttonA.isPressed,
            grabPressed: gamepad.leftShoulder.isPressed,
            interactionPressed: gamepad.buttonB.isPressed,
            undoPressed: gamepad.buttonY.isPressed,
            rewindPressed: gamepad.buttonY.isPressed,
            pausePressed: gamepad.buttonMenu.isPressed,
            hintPressed: gamepad.buttonOptions?.isPressed ?? false,
            cameraCyclePressed: gamepad.rightShoulder.isPressed
        )
        latestSnapshot = snapshot
        return snapshot
    }

    func cancelHeldInputs() {
        latestSnapshot = ControllerInputSnapshot()
    }

    private func connect(_ controller: GCController) {
        guard controller.extendedGamepad != nil else { return }
        activeController = controller
        activeControllerName = controller.vendorName ?? "Connected controller"
        profileName = controller.extendedGamepad.map { String(describing: type(of: $0)) }
        isConnected = true
        latestSnapshot = ControllerInputSnapshot()
    }

    private func disconnect(_ controller: GCController) {
        guard activeController === controller else { return }
        clearConnection()
    }

    private func clearConnection() {
        activeController = nil
        activeControllerName = nil
        profileName = nil
        isConnected = false
        cancelHeldInputs()
    }
}
