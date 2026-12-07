import Foundation
import Observation
import UIKit

enum ControlHandedness: String, CaseIterable, Identifiable, Codable {
    case right
    case left

    var id: String { rawValue }
    var title: String { self == .right ? "Right-handed" : "Left-handed" }
}

enum GrabInputBehavior: String, CaseIterable, Identifiable, Codable {
    case hold
    case toggle

    var id: String { rawValue }
    var title: String { self == .hold ? "Hold to grab" : "Toggle grab" }
}

@MainActor
@Observable
final class ControlPreferences {
    enum Limits {
        static let controlScale = 0.8...1.3
        static let controlOpacity = 0.4...1.0
        static let analogSensitivity = 0.6...1.6
        static let analogDeadZone = 0.05...0.45
        static let audioVolume = 0.0...1.0
    }

    enum Keys {
        static let controlMode = "PushNMove.controlMode.v1"
        static let handedness = "PushNMove.controls.handedness.v1"
        static let controlScale = "PushNMove.controls.scale.v1"
        static let controlOpacity = "PushNMove.controls.opacity.v1"
        static let analogSensitivity = "PushNMove.controls.sensitivity.v1"
        static let analogDeadZone = "PushNMove.controls.deadZone.v1"
        static let showInvisibleGuides = "PushNMove.controls.guides.v1"
        static let grabBehavior = "PushNMove.controls.grabBehavior.v1"
        static let hapticsEnabled = "PushNMove.controls.haptics.v1"
        static let reducedDecorativeMotion = "PushNMove.controls.reducedMotion.v1"
        static let nonColorIdentifiers = "PushNMove.controls.nonColorIdentifiers.v1"
        static let controllerEnabled = "PushNMove.controller.enabled.v1"
        static let controllerHidesTouch = "PushNMove.controller.hidesTouch.v1"
        static let masterVolume = "PushNMove.audio.master.v1"
        static let musicVolume = "PushNMove.audio.music.v1"
        static let soundEffectsVolume = "PushNMove.audio.sfx.v1"
        static let audioMuted = "PushNMove.audio.muted.v1"
    }

    static let defaultControlMode = GameControlMode.invisible
    static let defaultHandedness = ControlHandedness.right
    static let defaultControlScale = 1.0
    static let defaultControlOpacity = 1.0
    static let defaultAnalogSensitivity = 1.0
    static let defaultAnalogDeadZone = 0.25
    static let defaultShowInvisibleGuides = false
    static let defaultGrabBehavior = GrabInputBehavior.hold
    static let defaultHapticsEnabled = true
    static let defaultReducedDecorativeMotion = false
    static let defaultNonColorIdentifiers = false
    static let defaultControllerEnabled = true
    static let defaultControllerHidesTouch = false
    static let defaultMasterVolume = 0.8
    static let defaultMusicVolume = 0.55
    static let defaultSoundEffectsVolume = 0.8
    static let defaultAudioMuted = false

    @ObservationIgnored private let defaults: UserDefaults
    private var storedControlMode: GameControlMode
    private var storedHandedness: ControlHandedness
    private var storedControlScale: Double
    private var storedControlOpacity: Double
    private var storedAnalogSensitivity: Double
    private var storedAnalogDeadZone: Double
    private var storedShowInvisibleGuides: Bool
    private var storedGrabBehavior: GrabInputBehavior
    private var storedHapticsEnabled: Bool
    private var storedReducedDecorativeMotion: Bool
    private var storedNonColorIdentifiers: Bool
    private var storedControllerEnabled: Bool
    private var storedControllerHidesTouch: Bool
    private var storedMasterVolume: Double
    private var storedMusicVolume: Double
    private var storedSoundEffectsVolume: Double
    private var storedAudioMuted: Bool

    var controlMode: GameControlMode {
        get { storedControlMode }
        set { storedControlMode = newValue; defaults.set(newValue.rawValue, forKey: Keys.controlMode) }
    }
    var handedness: ControlHandedness {
        get { storedHandedness }
        set { storedHandedness = newValue; defaults.set(newValue.rawValue, forKey: Keys.handedness) }
    }
    var controlScale: Double {
        get { storedControlScale }
        set { storedControlScale = store(newValue, range: Limits.controlScale, key: Keys.controlScale) }
    }
    var controlOpacity: Double {
        get { storedControlOpacity }
        set { storedControlOpacity = store(newValue, range: Limits.controlOpacity, key: Keys.controlOpacity) }
    }
    var analogSensitivity: Double {
        get { storedAnalogSensitivity }
        set { storedAnalogSensitivity = store(newValue, range: Limits.analogSensitivity, key: Keys.analogSensitivity) }
    }
    var analogDeadZone: Double {
        get { storedAnalogDeadZone }
        set { storedAnalogDeadZone = store(newValue, range: Limits.analogDeadZone, key: Keys.analogDeadZone) }
    }
    var showInvisibleGuides: Bool {
        get { storedShowInvisibleGuides }
        set { storedShowInvisibleGuides = newValue; defaults.set(newValue, forKey: Keys.showInvisibleGuides) }
    }
    var grabBehavior: GrabInputBehavior {
        get { storedGrabBehavior }
        set { storedGrabBehavior = newValue; defaults.set(newValue.rawValue, forKey: Keys.grabBehavior) }
    }
    var hapticsEnabled: Bool {
        get { storedHapticsEnabled }
        set { storedHapticsEnabled = newValue; defaults.set(newValue, forKey: Keys.hapticsEnabled) }
    }
    var reducedDecorativeMotion: Bool {
        get { storedReducedDecorativeMotion }
        set { storedReducedDecorativeMotion = newValue; defaults.set(newValue, forKey: Keys.reducedDecorativeMotion) }
    }
    var nonColorIdentifiers: Bool {
        get { storedNonColorIdentifiers }
        set { storedNonColorIdentifiers = newValue; defaults.set(newValue, forKey: Keys.nonColorIdentifiers) }
    }
    var controllerEnabled: Bool {
        get { storedControllerEnabled }
        set { storedControllerEnabled = newValue; defaults.set(newValue, forKey: Keys.controllerEnabled) }
    }
    var controllerHidesTouch: Bool {
        get { storedControllerHidesTouch }
        set { storedControllerHidesTouch = newValue; defaults.set(newValue, forKey: Keys.controllerHidesTouch) }
    }
    var masterVolume: Double {
        get { storedMasterVolume }
        set { storedMasterVolume = store(newValue, range: Limits.audioVolume, key: Keys.masterVolume) }
    }
    var musicVolume: Double {
        get { storedMusicVolume }
        set { storedMusicVolume = store(newValue, range: Limits.audioVolume, key: Keys.musicVolume) }
    }
    var soundEffectsVolume: Double {
        get { storedSoundEffectsVolume }
        set { storedSoundEffectsVolume = store(newValue, range: Limits.audioVolume, key: Keys.soundEffectsVolume) }
    }
    var audioMuted: Bool {
        get { storedAudioMuted }
        set { storedAudioMuted = newValue; defaults.set(newValue, forKey: Keys.audioMuted) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        storedControlMode = GameControlMode(rawValue: defaults.string(forKey: Keys.controlMode) ?? "") ?? Self.defaultControlMode
        storedHandedness = ControlHandedness(rawValue: defaults.string(forKey: Keys.handedness) ?? "") ?? Self.defaultHandedness
        storedControlScale = Self.storedDouble(defaults, key: Keys.controlScale, fallback: Self.defaultControlScale, range: Limits.controlScale)
        storedControlOpacity = Self.storedDouble(defaults, key: Keys.controlOpacity, fallback: Self.defaultControlOpacity, range: Limits.controlOpacity)
        storedAnalogSensitivity = Self.storedDouble(defaults, key: Keys.analogSensitivity, fallback: Self.defaultAnalogSensitivity, range: Limits.analogSensitivity)
        storedAnalogDeadZone = Self.storedDouble(defaults, key: Keys.analogDeadZone, fallback: Self.defaultAnalogDeadZone, range: Limits.analogDeadZone)
        storedShowInvisibleGuides = Self.storedBool(defaults, key: Keys.showInvisibleGuides, fallback: Self.defaultShowInvisibleGuides)
        storedGrabBehavior = GrabInputBehavior(rawValue: defaults.string(forKey: Keys.grabBehavior) ?? "") ?? Self.defaultGrabBehavior
        storedHapticsEnabled = Self.storedBool(defaults, key: Keys.hapticsEnabled, fallback: Self.defaultHapticsEnabled)
        storedReducedDecorativeMotion = Self.storedBool(defaults, key: Keys.reducedDecorativeMotion, fallback: Self.defaultReducedDecorativeMotion)
        storedNonColorIdentifiers = Self.storedBool(defaults, key: Keys.nonColorIdentifiers, fallback: Self.defaultNonColorIdentifiers)
        storedControllerEnabled = Self.storedBool(defaults, key: Keys.controllerEnabled, fallback: Self.defaultControllerEnabled)
        storedControllerHidesTouch = Self.storedBool(defaults, key: Keys.controllerHidesTouch, fallback: Self.defaultControllerHidesTouch)
        storedMasterVolume = Self.storedDouble(defaults, key: Keys.masterVolume, fallback: Self.defaultMasterVolume, range: Limits.audioVolume)
        storedMusicVolume = Self.storedDouble(defaults, key: Keys.musicVolume, fallback: Self.defaultMusicVolume, range: Limits.audioVolume)
        storedSoundEffectsVolume = Self.storedDouble(defaults, key: Keys.soundEffectsVolume, fallback: Self.defaultSoundEffectsVolume, range: Limits.audioVolume)
        storedAudioMuted = Self.storedBool(defaults, key: Keys.audioMuted, fallback: Self.defaultAudioMuted)
    }

    func restoreDefaults() {
        controlMode = Self.defaultControlMode
        handedness = Self.defaultHandedness
        controlScale = Self.defaultControlScale
        controlOpacity = Self.defaultControlOpacity
        analogSensitivity = Self.defaultAnalogSensitivity
        analogDeadZone = Self.defaultAnalogDeadZone
        showInvisibleGuides = Self.defaultShowInvisibleGuides
        grabBehavior = Self.defaultGrabBehavior
        hapticsEnabled = Self.defaultHapticsEnabled
        reducedDecorativeMotion = Self.defaultReducedDecorativeMotion
        nonColorIdentifiers = Self.defaultNonColorIdentifiers
        controllerEnabled = Self.defaultControllerEnabled
        controllerHidesTouch = Self.defaultControllerHidesTouch
        masterVolume = Self.defaultMasterVolume
        musicVolume = Self.defaultMusicVolume
        soundEffectsVolume = Self.defaultSoundEffectsVolume
        audioMuted = Self.defaultAudioMuted
    }

    func effectiveReducedMotion(systemReduceMotion: Bool) -> Bool {
        systemReduceMotion || reducedDecorativeMotion
    }

    private func store(_ value: Double, range: ClosedRange<Double>, key: String) -> Double {
        let clamped = value.isFinite ? min(max(value, range.lowerBound), range.upperBound) : range.lowerBound
        defaults.set(clamped, forKey: key)
        return clamped
    }

    private static func storedDouble(_ defaults: UserDefaults, key: String, fallback: Double, range: ClosedRange<Double>) -> Double {
        guard defaults.object(forKey: key) != nil else { return fallback }
        let value = defaults.double(forKey: key)
        guard value.isFinite, range.contains(value) else { return fallback }
        return value
    }

    private static func storedBool(_ defaults: UserDefaults, key: String, fallback: Bool) -> Bool {
        guard defaults.object(forKey: key) != nil else { return fallback }
        return defaults.bool(forKey: key)
    }
}

enum GameplayFeedback: Equatable {
    case lightImpact
    case mediumImpact
    case rigidImpact
    case success
    case warning
}

enum HapticFeedbackRouter {
    static func shouldPlay(_ feedback: GameplayFeedback, enabled: Bool) -> Bool { enabled }

    @MainActor
    static func play(_ feedback: GameplayFeedback, enabled: Bool) {
        guard shouldPlay(feedback, enabled: enabled) else { return }
        switch feedback {
        case .lightImpact: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .mediumImpact: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .rigidImpact: UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }
}

enum PuzzleVisualIdentifier {
    private static let symbols = ["●", "▲", "■", "◆", "✚", "★", "⬟", "◎"]

    static func symbol(for group: Int) -> String {
        let index = abs(group) % symbols.count
        return symbols[index]
    }
}
