import Foundation
import Testing
@testable import PushNMove

struct CP40ControllerSupportTests {
    @Test func analogDeadZoneSuppressesSmallInput() {
        let mapper = ControllerInputMapper(deadZone: 0.25)
        #expect(mapper.normalized(ControllerVector(x: 0.1, y: 0.1)) == .zero)
        #expect(mapper.normalized(ControllerVector(x: 1, y: 0)).x == 1)
    }

    @Test func analogInputIsNormalizedAndSensitivityIsBounded() {
        let mapper = ControllerInputMapper(deadZone: 0.25, sensitivity: 1.6)
        let vector = mapper.normalized(ControllerVector(x: 0.625, y: 0))
        #expect(vector.x > 0)
        #expect(vector.x <= 1)
        #expect(ControllerInputMapper(deadZone: 0, sensitivity: 4).deadZone == 0.05)
    }

    @Test func semanticMappingSupportsMovementAndSimultaneousJump() {
        let snapshot = ControllerInputSnapshot(
            leftStick: ControllerVector(x: 0.8, y: 0),
            jumpPressed: true
        )
        let actions = ControllerInputMapper().actions(from: snapshot)
        #expect(actions.contains(.move(ControllerVector(x: 0.7333333333333334, y: 0))))
        #expect(actions.contains(.jump))
    }

    @Test func dpadIsAClassicCardinalFallback() {
        let snapshot = ControllerInputSnapshot(dpad: ControllerVector(x: -1, y: 0))
        #expect(ControllerInputMapper().actions(from: snapshot) == [.move(ControllerVector(x: -1, y: 0))])
    }

    @Test func heldRewindAndPauseAreSemanticActions() {
        let snapshot = ControllerInputSnapshot(undoPressed: true, pausePressed: true)
        let actions = ControllerInputMapper().actions(from: snapshot)
        #expect(actions.contains(.undo))
        #expect(actions.contains(.rewind(true)))
        #expect(actions.contains(.pause))
    }

    @Test func inputArbitrationAvoidsImplicitMultiplayer() {
        #expect(ControllerInputArbitrator.accepts(.controller, while: nil))
        #expect(ControllerInputArbitrator.accepts(.controller, while: .controller))
        #expect(!ControllerInputArbitrator.accepts(.touch, while: .controller))
    }
}
