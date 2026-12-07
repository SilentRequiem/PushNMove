import Testing
import simd
@testable import PushNMove

struct ARPlacementTests {
    @Test func placementRequiresSurfaceAndPreventsDuplicateAnchors() {
        var state = ARPlacementStateMachine()
        let rejectedBeforeSurface = state.apply(.place(ARBoardTransform()))
        let detected = state.apply(.surfaceDetected)
        let placed = state.apply(.place(ARBoardTransform(translation: [1, 2, 3])))
        #expect(!rejectedBeforeSurface)
        #expect(detected)
        #expect(placed)
        #expect(state.isPlaced)
        let duplicate = state.apply(.place(ARBoardTransform()))
        #expect(!duplicate)
    }

    @Test func removePlacementReturnsToScanning() {
        var state = ARPlacementStateMachine()
        _ = state.apply(.surfaceDetected)
        _ = state.apply(.place(ARBoardTransform()))
        let removed = state.apply(.removePlacement)
        #expect(removed)
        #expect(!state.isPlaced)
        #expect(state.phase == .scanning)
    }

    @Test func trackingInterruptionPreservesAnchorAndPlacement() {
        var state = ARPlacementStateMachine()
        _ = state.apply(.surfaceDetected)
        _ = state.apply(.place(ARBoardTransform()))
        let limited = state.apply(.trackingLimited("Move slowly"))
        let normal = state.apply(.trackingNormal)
        #expect(limited)
        #expect(normal)
        #expect(state.isPlaced)
    }

    @Test func adjustmentLifecycleDoesNotChangeLogicalPlacement() {
        var state = ARPlacementStateMachine()
        _ = state.apply(.surfaceDetected)
        _ = state.apply(.place(ARBoardTransform(scale: 0.4)))
        let began = state.apply(.beginAdjustment)
        let finished = state.apply(.finishAdjustment)
        #expect(began)
        #expect(finished)
        #expect(state.isPlaced)
    }

    @Test func scaleIsClampedToSafePhysicalBounds() {
        #expect(ARBoardTransform(scale: 0.001).scale == ARBoardTransform.minimumScale)
        #expect(ARBoardTransform(scale: 99).scale == ARBoardTransform.maximumScale)
        let transform = ARBoardTransform(scale: 0.4).changingScale(by: 10)
        #expect(transform.scale == ARBoardTransform.maximumScale)
    }

    @Test func worldAndLocalCoordinatesRoundTripAcrossRotationAndScale() {
        let transform = ARBoardTransform(translation: [0.7, 0.2, -1.1], yaw: .pi / 3, scale: 0.42)
        let local = SIMD3<Float>(0.15, 0.4, -0.22)
        let world = ARCoordinateConverter.worldPosition(for: local, using: transform)
        let recovered = ARCoordinateConverter.localPosition(for: world, using: transform)
        #expect(simd_distance(local, recovered) < 0.0001)
    }

    @Test func transformKeepsBoardLocalCoordinatesIndependentOfScale() {
        let local = SIMD3<Float>(0.2, 0, -0.3)
        let first = ARCoordinateConverter.localPosition(
            for: ARCoordinateConverter.worldPosition(
                for: local,
                using: ARBoardTransform(scale: 0.2)
            ),
            using: ARBoardTransform(scale: 0.2)
        )
        let second = ARCoordinateConverter.localPosition(
            for: ARCoordinateConverter.worldPosition(
                for: local,
                using: ARBoardTransform(scale: 0.8)
            ),
            using: ARBoardTransform(scale: 0.8)
        )
        #expect(simd_distance(first, second) < 0.0001)
    }

    @Test func unavailableStateHasExplicitReason() {
        let state = ARPlacementStateMachine(available: false)
        if case .unavailable(let message) = state.phase {
            #expect(!message.isEmpty)
        } else {
            Issue.record("Expected unavailable state")
        }
    }
}
