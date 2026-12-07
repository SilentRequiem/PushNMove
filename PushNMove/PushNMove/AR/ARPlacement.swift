import Foundation
import ARKit
import AVFoundation
import simd

/// The user-visible AR lifecycle. The simulator state is deliberately explicit:
/// a fallback preview must never be mistaken for camera-based AR.
enum ARPlacementPhase: Equatable, Sendable {
    case unavailable(String)
    case scanning
    case surfaceDetected
    case placed
    case adjusting
    case trackingLimited(String)
    case interrupted(String)
}

enum ARPlacementEvent: Equatable, Sendable {
    case surfaceDetected
    case place(ARBoardTransform)
    case updateTransform(ARBoardTransform)
    case confirm
    case beginAdjustment
    case finishAdjustment
    case removePlacement
    case trackingLimited(String)
    case trackingNormal
    case interrupted(String)
    case resume
    case unavailable(String)
}

struct ARBoardTransform: Equatable, Sendable {
    var translation: SIMD3<Float>
    var yaw: Float
    var scale: Float

    static let defaultScale: Float = 0.35
    static let minimumScale: Float = 0.12
    static let maximumScale: Float = 1.0

    init(
        translation: SIMD3<Float> = .zero,
        yaw: Float = 0,
        scale: Float = defaultScale
    ) {
        self.translation = translation
        self.yaw = yaw
        self.scale = min(max(scale, Self.minimumScale), Self.maximumScale)
    }

    func changingScale(by delta: Float) -> ARBoardTransform {
        var copy = self
        copy.scale = min(max(scale * delta, Self.minimumScale), Self.maximumScale)
        return copy
    }

    func changingYaw(by delta: Float) -> ARBoardTransform {
        var copy = self
        copy.yaw += delta
        return copy
    }
}

/// A deterministic placement reducer used by both the live AR session and tests.
struct ARPlacementStateMachine: Equatable, Sendable {
    private(set) var phase: ARPlacementPhase
    private(set) var transform = ARBoardTransform()
    private(set) var anchorID: UUID?

    init(available: Bool = true) {
        phase = available ? .scanning : .unavailable("AR is unavailable on this device.")
    }

    var isPlaced: Bool {
        if case .placed = phase { return true }
        if case .adjusting = phase { return true }
        return false
    }

    @discardableResult
    mutating func apply(_ event: ARPlacementEvent) -> Bool {
        switch event {
        case .surfaceDetected:
            guard case .scanning = phase else { return false }
            phase = .surfaceDetected
            return true
        case .place(let newTransform):
            guard case .surfaceDetected = phase, anchorID == nil else { return false }
            transform = newTransform
            anchorID = UUID()
            phase = .placed
            return true
        case .updateTransform(let newTransform):
            guard isPlaced else { return false }
            transform = newTransform
            return true
        case .confirm:
            guard case .surfaceDetected = phase else { return false }
            return false
        case .beginAdjustment:
            guard isPlaced else { return false }
            phase = .adjusting
            return true
        case .finishAdjustment:
            guard case .adjusting = phase else { return false }
            phase = .placed
            return true
        case .removePlacement:
            guard anchorID != nil else { return false }
            anchorID = nil
            phase = .scanning
            transform = ARBoardTransform()
            return true
        case .trackingLimited(let message):
            guard isPlaced else { return false }
            phase = .trackingLimited(message)
            return true
        case .trackingNormal:
            guard case .trackingLimited = phase else { return false }
            phase = .placed
            return true
        case .interrupted(let message):
            guard isPlaced else { return false }
            phase = .interrupted(message)
            return true
        case .resume:
            guard case .interrupted = phase else { return false }
            phase = anchorID == nil ? .scanning : .placed
            return true
        case .unavailable(let message):
            phase = .unavailable(message)
            return true
        }
    }
}

enum ARCapability {
    static var isSupported: Bool {
#if targetEnvironment(simulator)
        return false
#else
        return ARWorldTrackingConfiguration.isSupported
#endif
    }

    static var simulatorFallbackMessage: String {
        "AR camera tracking is unavailable in the Simulator. You can inspect the placement and gameplay flow here, but this is not camera-based AR."
    }

    static var cameraPermissionDenied: Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return status == .denied || status == .restricted
    }

    static var cameraPermissionMessage: String {
        "Camera access is needed to preview a puzzle on a real surface. Enable Camera in Settings and try again."
    }
}

enum ARPreviewSizing {
    static let targetWidth: Float = 0.38
    static let minimumScale: Float = 0.04
    static let maximumScale: Float = 0.8

    static func scale(for level: Level) -> Float {
        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        let width = max(BoardRenderer.blockSize, Float(max(level.width - 1, 1)) * spacing + BoardRenderer.blockSize)
        return min(max(targetWidth / width, minimumScale), maximumScale)
    }

    static func boardHeight(for level: Level) -> Float {
        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        return max(BoardRenderer.blockSize, Float(max(level.height - 1, 1)) * spacing + BoardRenderer.blockSize)
    }

    static func restingOffset(for level: Level, scale: Float) -> Float {
        boardHeight(for: level) * scale / 2
    }
}

/// Converts board-local coordinates into the anchored world frame. Logical puzzle
/// coordinates never depend on the physical board scale or rotation.
enum ARCoordinateConverter {
    static func worldPosition(
        for local: SIMD3<Float>,
        using transform: ARBoardTransform
    ) -> SIMD3<Float> {
        let c = cos(transform.yaw)
        let s = sin(transform.yaw)
        let rotated = SIMD3<Float>(
            (local.x * c) - (local.z * s),
            local.y,
            (local.x * s) + (local.z * c)
        )
        return transform.translation + rotated * transform.scale
    }

    static func localPosition(
        for world: SIMD3<Float>,
        using transform: ARBoardTransform
    ) -> SIMD3<Float> {
        let scaled = (world - transform.translation) / transform.scale
        let c = cos(transform.yaw)
        let s = sin(transform.yaw)
        return SIMD3<Float>(
            (scaled.x * c) + (scaled.z * s),
            scaled.y,
            (-scaled.x * s) + (scaled.z * c)
        )
    }
}
