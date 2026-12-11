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

enum PushNMovePlatform {
    static var isRunningOnMac: Bool { ProcessInfo.processInfo.isiOSAppOnMac }
}

enum KeyboardGameplayAction: String, CaseIterable, Codable, Identifiable {
    case moveForward
    case moveBackward
    case moveLeft
    case moveRight
    case jump
    case grab
    case rewind
    case pause

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moveForward: "Move forward"
        case .moveBackward: "Move backward"
        case .moveLeft: "Move left"
        case .moveRight: "Move right"
        case .jump: "Jump"
        case .grab: "Grab / Release"
        case .rewind: "Rewind"
        case .pause: "Pause"
        }
    }
}

enum KeyboardKey: String, CaseIterable, Codable, Identifiable {
    case a, b, c, d, e, f, g, h, i, j, k, l, m
    case n, o, p, q, r, s, t, u, v, w, x, y, z
    case zero, one, two, three, four, five, six, seven, eight, nine
    case upArrow, downArrow, leftArrow, rightArrow
    case space, returnKey, escape, tab, delete, pageUp, pageDown, home, end
    case f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12

    var id: String { rawValue }

    var title: String {
        switch self {
        case .upArrow: "Up Arrow"
        case .downArrow: "Down Arrow"
        case .leftArrow: "Left Arrow"
        case .rightArrow: "Right Arrow"
        case .space: "Space"
        case .returnKey: "Return"
        case .escape: "Escape"
        case .tab: "Tab"
        case .delete: "Delete"
        case .pageUp: "Page Up"
        case .pageDown: "Page Down"
        case .home: "Home"
        case .end: "End"
        case .f1: "F1"; case .f2: "F2"; case .f3: "F3"; case .f4: "F4"
        case .f5: "F5"; case .f6: "F6"; case .f7: "F7"; case .f8: "F8"
        case .f9: "F9"; case .f10: "F10"; case .f11: "F11"; case .f12: "F12"
        default: rawValue.uppercased()
        }
    }

    /// The characters reported by SwiftUI's hardware keyboard events.
    var eventCharacters: String {
        switch self {
        case .a: "a"; case .b: "b"; case .c: "c"; case .d: "d"; case .e: "e"
        case .f: "f"; case .g: "g"; case .h: "h"; case .i: "i"; case .j: "j"
        case .k: "k"; case .l: "l"; case .m: "m"; case .n: "n"; case .o: "o"
        case .p: "p"; case .q: "q"; case .r: "r"; case .s: "s"; case .t: "t"
        case .u: "u"; case .v: "v"; case .w: "w"; case .x: "x"; case .y: "y"; case .z: "z"
        case .zero: "0"; case .one: "1"; case .two: "2"; case .three: "3"; case .four: "4"
        case .five: "5"; case .six: "6"; case .seven: "7"; case .eight: "8"; case .nine: "9"
        case .upArrow: "\u{F700}"; case .downArrow: "\u{F701}"; case .leftArrow: "\u{F702}"; case .rightArrow: "\u{F703}"
        case .space: " "; case .returnKey: "\r"; case .escape: "\u{1B}"; case .tab: "\t"
        case .delete: "\u{8}"; case .pageUp: "\u{F72C}"; case .pageDown: "\u{F72D}"; case .home: "\u{F729}"; case .end: "\u{F72B}"
        case .f1: "\u{F704}"; case .f2: "\u{F705}"; case .f3: "\u{F706}"; case .f4: "\u{F707}"
        case .f5: "\u{F708}"; case .f6: "\u{F709}"; case .f7: "\u{F70A}"; case .f8: "\u{F70B}"
        case .f9: "\u{F70C}"; case .f10: "\u{F70D}"; case .f11: "\u{F70E}"; case .f12: "\u{F70F}"
        }
    }
}

struct KeyboardBinding: Codable, Equatable {
    var primary: KeyboardKey?
    var secondary: KeyboardKey?

    var keys: [KeyboardKey] { [primary, secondary].compactMap { $0 } }
}

/// Pure keyboard state used by the Mac input layer. Keeping this separate from
/// the view makes simultaneous keys and focus-loss cleanup deterministic.
struct KeyboardInputState: Equatable {
    private(set) var pressed: Set<KeyboardGameplayAction> = []

    mutating func press(_ action: KeyboardGameplayAction) -> Bool {
        pressed.insert(action).inserted
    }

    mutating func release(_ action: KeyboardGameplayAction) {
        pressed.remove(action)
    }

    mutating func reset() {
        pressed.removeAll()
    }

    var directionalInput: DirectionalInput {
        var vector = SIMD2<Float>.zero
        if pressed.contains(.moveForward) { vector.y += 1 }
        if pressed.contains(.moveBackward) { vector.y -= 1 }
        if pressed.contains(.moveLeft) { vector.x -= 1 }
        if pressed.contains(.moveRight) { vector.x += 1 }
        return DirectionalInput(vector: vector)
    }
}

@MainActor
@Observable
final class ControlPreferences {
    enum Limits {
        static let controlScale = 0.8...1.3
        static let controlOpacity = 0.4...1.0
        static let analogSensitivity = 0.6...1.6
        static let analogDeadZone = 0.05...0.45
        static let musicVolume = 0.0...1.0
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
        static let musicEnabled = "PushNMove.music.enabled.v1"
        static let musicVolume = "PushNMove.music.volume.v1"
        static let keyboardBindings = "PushNMove.keyboard.bindings.v1"
        static let keyboardEnabled = "PushNMove.keyboard.enabled.v1"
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
    static let defaultMusicEnabled = true
    static let defaultMusicVolume = 0.7
    nonisolated static let defaultKeyboardBindings: [KeyboardGameplayAction: KeyboardBinding] = [
        .moveForward: KeyboardBinding(primary: .w, secondary: .upArrow),
        .moveBackward: KeyboardBinding(primary: .s, secondary: .downArrow),
        .moveLeft: KeyboardBinding(primary: .a, secondary: .leftArrow),
        .moveRight: KeyboardBinding(primary: .d, secondary: .rightArrow),
        .jump: KeyboardBinding(primary: .space, secondary: nil),
        .grab: KeyboardBinding(primary: .returnKey, secondary: nil),
        .rewind: KeyboardBinding(primary: .r, secondary: nil),
        .pause: KeyboardBinding(primary: .escape, secondary: nil)
    ]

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
    private var storedMusicEnabled: Bool
    private var storedMusicVolume: Double
    private var storedKeyboardBindings: [KeyboardGameplayAction: KeyboardBinding]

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
    var musicEnabled: Bool {
        get { storedMusicEnabled }
        set { storedMusicEnabled = newValue; defaults.set(newValue, forKey: Keys.musicEnabled) }
    }
    var musicVolume: Double {
        get { storedMusicVolume }
        set { storedMusicVolume = store(newValue, range: Limits.musicVolume, key: Keys.musicVolume) }
    }

    var keyboardBindings: [KeyboardGameplayAction: KeyboardBinding] {
        get { storedKeyboardBindings }
        set {
            storedKeyboardBindings = Self.normalizedKeyboardBindings(newValue)
            if let data = try? JSONEncoder().encode(storedKeyboardBindings) {
                defaults.set(data, forKey: Keys.keyboardBindings)
            }
        }
    }

    var keyboardEnabled: Bool {
        get { PushNMovePlatform.isRunningOnMac && (defaults.object(forKey: Keys.keyboardEnabled) as? Bool ?? true) }
        set { defaults.set(newValue, forKey: Keys.keyboardEnabled) }
    }

    func keyboardBinding(for action: KeyboardGameplayAction) -> KeyboardBinding {
        keyboardBindings[action] ?? Self.defaultKeyboardBindings[action]!
    }

    func conflictingKeyboardActions(for key: KeyboardKey, excluding action: KeyboardGameplayAction) -> [KeyboardGameplayAction] {
        KeyboardGameplayAction.allCases.filter { candidate in
            candidate != action && keyboardBinding(for: candidate).keys.contains(key)
        }
    }

    func setKeyboardKey(_ key: KeyboardKey?, for action: KeyboardGameplayAction, slot: KeyboardBindingSlot) -> Bool {
        if let key, !conflictingKeyboardActions(for: key, excluding: action).isEmpty { return false }
        var binding = keyboardBinding(for: action)
        switch slot {
        case .primary: binding.primary = key
        case .secondary: binding.secondary = key
        }
        var updated = keyboardBindings
        updated[action] = binding
        keyboardBindings = updated
        return true
    }

    func restoreKeyboardDefaults() { keyboardBindings = Self.defaultKeyboardBindings }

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
        storedMusicEnabled = Self.storedBool(defaults, key: Keys.musicEnabled, fallback: Self.defaultMusicEnabled)
        storedMusicVolume = Self.storedDouble(defaults, key: Keys.musicVolume, fallback: Self.defaultMusicVolume, range: Limits.musicVolume)
        if let data = defaults.data(forKey: Keys.keyboardBindings),
           let decoded = try? JSONDecoder().decode([KeyboardGameplayAction: KeyboardBinding].self, from: data) {
            storedKeyboardBindings = Self.normalizedKeyboardBindings(decoded)
        } else {
            storedKeyboardBindings = Self.defaultKeyboardBindings
        }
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
        musicEnabled = Self.defaultMusicEnabled
        musicVolume = Self.defaultMusicVolume
        restoreKeyboardDefaults()
        keyboardEnabled = true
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

    private static func normalizedKeyboardBindings(_ bindings: [KeyboardGameplayAction: KeyboardBinding]) -> [KeyboardGameplayAction: KeyboardBinding] {
        var result = defaultKeyboardBindings
        for action in KeyboardGameplayAction.allCases where bindings[action] != nil {
            result[action] = bindings[action]
        }
        return result
    }
}

nonisolated enum KeyboardHUDFormatter {
    static func guide(
        bindings: [KeyboardGameplayAction: KeyboardBinding],
        grabBehavior: GrabInputBehavior
    ) -> String {
        let movementActions: [KeyboardGameplayAction] = [
            .moveForward, .moveBackward, .moveLeft, .moveRight
        ]
        let usesDefaultMovement = movementActions.allSatisfy { action in
            bindings[action] == ControlPreferences.defaultKeyboardBindings[action]
        }
        let movement = usesDefaultMovement
            ? "WASD / Arrows"
            : movementActions.map { label(for: $0, in: bindings) }
                .joined(separator: " / ")
        let grabTitle = grabBehavior == .hold ? "Grab (Hold)" : "Grab (Toggle)"
        return "Move: \(movement) · Jump: \(label(for: .jump, in: bindings)) · \(grabTitle): \(label(for: .grab, in: bindings)) · Rewind: \(label(for: .rewind, in: bindings))"
    }

    private static func label(
        for action: KeyboardGameplayAction,
        in bindings: [KeyboardGameplayAction: KeyboardBinding]
    ) -> String {
        let keys = bindings[action]?.keys ?? []
        return keys.isEmpty
            ? "—"
            : keys.map(\.title).joined(separator: " / ")
    }
}

enum KeyboardBindingSlot: String, CaseIterable, Identifiable {
    case primary, secondary
    var id: String { rawValue }
    var title: String { self == .primary ? "Primary" : "Secondary" }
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
