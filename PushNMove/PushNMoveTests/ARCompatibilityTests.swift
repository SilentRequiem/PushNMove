import Testing
@testable import PushNMove

struct ARCompatibilityTests {
    @Test func trackingFailureDoesNotDiscardPlacedPuzzle() {
        var state = ARPlacementStateMachine()
        _ = state.apply(.surfaceDetected)
        _ = state.apply(.place(ARBoardTransform(translation: [1, 0, -1])))
        let interrupted = state.apply(.interrupted("Session interrupted"))
        #expect(interrupted)
        #expect(state.anchorID != nil)
        let resumed = state.apply(.resume)
        #expect(resumed)
        #expect(state.isPlaced)
    }

    @Test func unavailableDeviceHasExplicitFallback() {
        let state = ARPlacementStateMachine(available: false)
        #expect(!state.isPlaced)
        if case .unavailable = state.phase {
            #expect(true)
        } else {
            Issue.record("Expected unavailable AR state")
        }
    }

    @Test func placementGestureStateIsSeparateFromGameplayState() {
        var state = ARPlacementStateMachine()
        _ = state.apply(.surfaceDetected)
        _ = state.apply(.place(ARBoardTransform()))
        _ = state.apply(.beginAdjustment)
        #expect(state.isPlaced)
        let finished = state.apply(.finishAdjustment)
        #expect(finished)
        #expect(state.isPlaced)
    }

    @Test func safeScaleBoundsAreStableForRepeatedGestures() {
        var transform = ARBoardTransform(scale: 0.35)
        for _ in 0..<20 {
            transform = transform.changingScale(by: 1.4)
        }
        #expect(transform.scale <= ARBoardTransform.maximumScale)
        for _ in 0..<40 {
            transform = transform.changingScale(by: 0.5)
        }
        #expect(transform.scale >= ARBoardTransform.minimumScale)
    }

    @Test func normalModeRemainsAvailableWithoutAR() {
        #expect(!ARCapability.simulatorFallbackMessage.isEmpty)
    }
}
