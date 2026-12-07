import Foundation
import Testing
@testable import PushNMove

struct CP51AudioTests {
    @Test func audioEventsCoverAuthoritativeFeedbackAndSuppressRapidRepeats() {
        var gate = AudioEventGate()
        let first = gate.accept(.blockExtend, at: 1)
        let second = gate.accept(.completion, at: 1)
        let walkFirst = gate.accept(.walk, at: 2)
        let walkSuppressed = gate.accept(.walk, at: 2.02)
        let walkLater = gate.accept(.walk, at: 2.1)
        #expect(first)
        #expect(second)
        #expect(walkFirst)
        #expect(!walkSuppressed)
        #expect(walkLater)
    }

    @Test @MainActor func audioPreferencesPersistAndClamp() {
        let defaults = UserDefaults(suiteName: "CP51AudioTests.preferences")!
        defaults.removePersistentDomain(forName: "CP51AudioTests.preferences")
        let preferences = ControlPreferences(defaults: defaults)
        preferences.masterVolume = 2
        preferences.musicVolume = -1
        preferences.soundEffectsVolume = 0.4
        preferences.audioMuted = true
        let restored = ControlPreferences(defaults: defaults)
        #expect(restored.masterVolume == 1)
        #expect(restored.musicVolume == 0)
        #expect(restored.soundEffectsVolume == 0.4)
        #expect(restored.audioMuted)
    }

    @Test func proceduralEventCatalogIsComplete() {
        #expect(AudioEvent.allCases.contains(.completion))
        #expect(AudioEvent.allCases.contains(.rewind))
        #expect(AudioEvent.allCases.count >= 17)
    }
}
