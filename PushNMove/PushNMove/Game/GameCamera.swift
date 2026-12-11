import Foundation
import RealityKit

/// Perspective and tracking are independent presentation choices. Neither one
/// changes gameplay directions or world coordinates.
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

enum CameraTrackingMode: String, CaseIterable, Equatable {
    case fixed
    case follow

    var title: String { self == .fixed ? "Fixed" : "Follow" }
    var next: CameraTrackingMode { self == .fixed ? .follow : .fixed }
}

enum GameCamera {
    static let name = "GameplayCamera"
    static let focusAnchorName = "CameraFocusAnchor"
    static let fieldOfViewDegrees: Float = 38
    static let transitionDuration: TimeInterval = 0.34
    static let followTransitionDuration: TimeInterval = 0.28
    static let longFollowTransitionDuration: TimeInterval = 0.58
    static let horizontalDeadZone: Float = 0.065
    static let verticalDeadZone: Float = 0.052

    static func spans(for level: Level) -> SIMD2<Float> {
        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        return [
            Float(max(0, level.width - 1)) * spacing + BoardRenderer.blockSize,
            Float(max(0, level.height - 1)) * spacing + BoardRenderer.blockSize
        ]
    }

    static let minimumDistance: Float = 1.05

    /// Frames the wall for a landscape iPhone screen. The earlier 1.72 m floor
    /// left small walls (and the character) filling only a sliver of the view;
    /// these factors keep the whole wall, floor, and switches visible while
    /// letting small and medium puzzles fill the screen.
    static func distance(for level: Level) -> Float {
        let span = spans(for: level)
        return max(minimumDistance, max(span.x * 1.35, span.y * 2.0))
    }

    static func fixedFocus(for level: Level) -> SIMD3<Float> {
        let span = spans(for: level)
        // A small downward bias retains the floor and floor-mounted switches.
        return [0, -max(0.035, span.y * 0.055), 0.07]
    }

    // Compatibility helpers retained for existing presentation tests.
    static func focus(for level: Level) -> SIMD3<Float> {
        fixedFocus(for: level)
    }

    static func eye(for mode: GameCameraMode, level: Level) -> SIMD3<Float> {
        fixedFocus(for: level) + eyeOffset(for: mode, level: level)
    }

    static func focusBounds(for level: Level) -> (minimum: SIMD3<Float>, maximum: SIMD3<Float>) {
        let span = spans(for: level)
        return (
            [-span.x * 0.31, -span.y * 0.30 - 0.08, 0.045],
            [span.x * 0.31, span.y * 0.30, 0.16]
        )
    }

    static func followFocus(
        previous: SIMD3<Float>,
        renderedPlayerPosition: SIMD3<Float>,
        level: Level
    ) -> SIMD3<Float> {
        var next = previous
        let deltaX = renderedPlayerPosition.x - previous.x
        let deltaY = renderedPlayerPosition.y - previous.y

        if abs(deltaX) > horizontalDeadZone {
            next.x = renderedPlayerPosition.x
                - horizontalDeadZone * (deltaX < 0 ? -1 : 1)
        }
        if abs(deltaY) > verticalDeadZone {
            next.y = renderedPlayerPosition.y
                - verticalDeadZone * (deltaY < 0 ? -1 : 1)
        }

        // Depth should remain readable without zooming on every pull step.
        next.z = 0.07 + min(max(renderedPlayerPosition.z - 0.06, 0), 0.3) * 0.12
        let bounds = focusBounds(for: level)
        return simd_clamp(next, bounds.minimum, bounds.maximum)
    }

    static func eyeOffset(for mode: GameCameraMode, level: Level) -> SIMD3<Float> {
        let distance = distance(for: level)
        switch mode {
        case .front:
            return [0, 0.17, distance]
        case .left:
            return [-distance * 0.42, 0.22, distance * 0.94]
        case .right:
            return [distance * 0.42, 0.22, distance * 0.94]
        }
    }

    static func transform(
        mode: GameCameraMode,
        focus: SIMD3<Float>,
        level: Level
    ) -> Transform {
        let destination = Entity()
        destination.look(
            at: focus,
            from: focus + eyeOffset(for: mode, level: level),
            relativeTo: nil
        )
        return destination.transform
    }

    static func followDuration(
        from previous: SIMD3<Float>,
        to focus: SIMD3<Float>
    ) -> TimeInterval {
        simd_distance(previous, focus) > 0.24
            ? longFollowTransitionDuration : followTransitionDuration
    }

    static func configureInitial(_ camera: PerspectiveCamera, in level: Level) {
        camera.camera.fieldOfViewInDegrees = fieldOfViewDegrees
        let focus = fixedFocus(for: level)
        camera.transform = transform(mode: .front, focus: focus, level: level)
        setFocusAnchor(focus, on: camera)
    }

    /// Applies only meaningful camera changes. Unrelated scene updates stay
    /// still, while follow targets outside the dead zone move with damping.
    static func apply(
        _ mode: GameCameraMode,
        tracking: CameraTrackingMode,
        renderedPlayerPosition: SIMD3<Float>,
        to camera: PerspectiveCamera,
        in level: Level
    ) {
        camera.camera.fieldOfViewInDegrees = fieldOfViewDegrees
        let previous = focusAnchor(on: camera) ?? fixedFocus(for: level)
        let focus = tracking == .fixed
            ? fixedFocus(for: level)
            : followFocus(
                previous: previous,
                renderedPlayerPosition: renderedPlayerPosition,
                level: level
            )
        let modeMarker = "CameraMode_\(mode.rawValue)_\(tracking.rawValue)"
        let unchangedMode = camera.children.contains { $0.name == modeMarker }
        let unchangedFocus = simd_distance(previous, focus) < 0.001
        guard !unchangedMode || !unchangedFocus else { return }

        camera.stopAllAnimations(recursive: false)
        camera.move(
            to: transform(mode: mode, focus: focus, level: level),
            relativeTo: nil,
            duration: unchangedMode
                ? followDuration(from: previous, to: focus)
                : transitionDuration,
            timingFunction: .easeInOut
        )
        setFocusAnchor(focus, on: camera)

        for child in Array(camera.children) where child.name.hasPrefix("CameraMode_") {
            child.removeFromParent()
        }
        let marker = Entity()
        marker.name = modeMarker
        camera.addChild(marker)
    }

    private static func focusAnchor(on camera: PerspectiveCamera) -> SIMD3<Float>? {
        camera.children.first(where: { $0.name == focusAnchorName })?.position
    }

    private static func setFocusAnchor(
        _ focus: SIMD3<Float>,
        on camera: PerspectiveCamera
    ) {
        if let anchor = camera.children.first(where: { $0.name == focusAnchorName }) {
            anchor.position = focus
        } else {
            let anchor = Entity()
            anchor.name = focusAnchorName
            anchor.position = focus
            camera.addChild(anchor)
        }
    }
}
