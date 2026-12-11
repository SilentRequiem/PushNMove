import Foundation
import Testing
@testable import PushNMove

@MainActor
struct InvisibleTouchTests {
    @Test
    func touchRegionsStaySplitAtTheScreenMidpoint() {
        #expect(InvisibleTouchRules.region(for: 0, width: 400) == .movement)
        #expect(InvisibleTouchRules.region(for: 199, width: 400) == .movement)
        #expect(InvisibleTouchRules.region(for: 200, width: 400) == .action)
        #expect(InvisibleTouchRules.region(for: 399, width: 400) == .action)
    }

    @Test
    func touchQuickRightTapQualifiesAsJump() {
        #expect(InvisibleTouchRules.isTap(duration: 0.1, travel: 0))
        #expect(InvisibleTouchRules.isTap(duration: 0.2, travel: 28))
        #expect(!InvisibleTouchRules.isTap(duration: 0.1, travel: 29))
    }

    @Test
    func touchLongRightPressIsNotMistakenForTap() {
        let threshold = InvisibleTouchRules.holdDuration
        #expect(!InvisibleTouchRules.isHold(duration: threshold - 0.01))
        #expect(InvisibleTouchRules.isHold(duration: threshold))
        #expect(!InvisibleTouchRules.isTap(duration: threshold, travel: 0))
    }

    @Test
    func handednessMirrorsTouchRegionsWithoutChangingDirections() {
        #expect(InvisibleTouchRules.region(for: 20, width: 200, handedness: .right) == .movement)
        #expect(InvisibleTouchRules.region(for: 180, width: 200, handedness: .left) == .movement)
        #expect(InvisibleTouchRules.direction(for: CGSize(width: 40, height: 0)) == .right)
    }

    @Test
    func grabBehaviorMapsHoldAndToggleToAuthoritativeActions() {
        #expect(!InvisibleTouchRules.holdAction(isGrabbing: true, behavior: .hold).isReleaseGrab)
        #expect(InvisibleTouchRules.holdAction(isGrabbing: true, behavior: .toggle).isReleaseGrab)
    }
}
