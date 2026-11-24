import RealityKit

/// Presentation-only camera views. Input directions and puzzle state remain
/// defined in GameState and do not rotate with the camera.
enum GameCameraMode: String, CaseIterable, Equatable {
    case front
    case left
    case right

    var title: String {
        switch self {
        case .front: return "Front"
        case .left: return "Left angle"
        case .right: return "Right angle"
        }
    }

    var next: GameCameraMode {
        switch self {
        case .front: return .left
        case .left: return .right
        case .right: return .front
        }
    }
}

enum GameCamera {
    static let name = "GameplayCamera"
    private static let modeMarkerPrefix = "CameraViewMode_"

    static func distance(for level: Level) -> Float {
        let horizontalSpan = Float(level.width)
            * (BoardRenderer.blockSize + BoardRenderer.blockGap)
        let verticalSpan = Float(level.height)
            * (BoardRenderer.blockSize + BoardRenderer.blockGap)

        return max(1.05, max(horizontalSpan * 1.25, verticalSpan * 1.7))
    }

    static func focus(for level: Level) -> SIMD3<Float> {
        [0, -0.05, 0.05]
    }

    static func eye(for mode: GameCameraMode, level: Level) -> SIMD3<Float> {
        let distance = distance(for: level)
        switch mode {
        case .front:
            // Matches the revised nearly-front view used in local playtests.
            return [0.11, 0.05, distance]
        case .left:
            return [-distance * 0.52, 0.18, distance * 0.92]
        case .right:
            return [distance * 0.52, 0.18, distance * 0.92]
        }
    }

    /// Only move the camera after a mode change or a fresh RealityView scene.
    /// Unrelated game updates never restart the camera's transition.
    static func apply(
        _ mode: GameCameraMode,
        to camera: PerspectiveCamera,
        in level: Level
    ) {
        let markerName = modeMarkerPrefix + mode.rawValue
        if camera.children.contains(where: { $0.name == markerName }) {
            return
        }

        for child in Array(camera.children)
        where child.name.hasPrefix(modeMarkerPrefix) {
            child.removeFromParent()
        }

        let destination = Entity()
        destination.look(
            at: focus(for: level),
            from: eye(for: mode, level: level),
            relativeTo: nil
        )

        camera.move(
            to: destination.transform,
            relativeTo: nil,
            duration: 0.32,
            timingFunction: .easeInOut
        )

        let marker = Entity()
        marker.name = markerName
        camera.addChild(marker)
    }
}
