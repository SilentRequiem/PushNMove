import AVFoundation
import Foundation

enum AudioEvent: String, CaseIterable, Sendable {
    case menu
    case confirm
    case cancel
    case walk
    case jump
    case land
    case grab
    case release
    case blockExtend
    case blockRetract
    case rejected
    case manhole
    case pulloutSwitch
    case resetSwitch
    case undo
    case rewind
    case completion

    var frequency: Double {
        switch self {
        case .menu: 520
        case .confirm: 660
        case .cancel: 260
        case .walk: 180
        case .jump: 430
        case .land: 220
        case .grab: 350
        case .release: 300
        case .blockExtend: 590
        case .blockRetract: 410
        case .rejected: 120
        case .manhole: 740
        case .pulloutSwitch: 820
        case .resetSwitch: 280
        case .undo: 500
        case .rewind: 240
        case .completion: 880
        }
    }

    var duration: Double {
        switch self {
        case .walk, .rewind: 0.045
        case .completion: 0.42
        default: 0.14
        }
    }

    var isRepeating: Bool {
        self == .walk || self == .rewind
    }
}

struct AudioEventGate: Sendable {
    private(set) var lastEvent: AudioEvent?
    private(set) var lastEventTime: TimeInterval = -.greatestFiniteMagnitude

    mutating func accept(_ event: AudioEvent, at time: TimeInterval) -> Bool {
        let minimumInterval: TimeInterval = event.isRepeating ? 0.08 : 0
        guard lastEvent != event || time - lastEventTime >= minimumInterval else { return false }
        lastEvent = event
        lastEventTime = time
        return true
    }
}

@MainActor
final class AudioManager {
    static let shared = AudioManager()

    private var effects: [AVAudioPlayer] = []
    private var musicPlayer: AVAudioPlayer?
    private var gate = AudioEventGate()
    private var preferences: ControlPreferences?
    private var isActive = false

    func start(using preferences: ControlPreferences) {
        self.preferences = preferences
        configureSession()
        isActive = true
        if !preferences.audioMuted {
            playMusicIfNeeded()
        }
    }

    func stop() {
        musicPlayer?.stop()
        musicPlayer = nil
        effects.removeAll()
        isActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func setAppActive(_ active: Bool) {
        guard isActive else { return }
        if active {
            configureSession()
            playMusicIfNeeded()
        } else {
            musicPlayer?.pause()
            effects.removeAll()
        }
    }

    func updateSettings() {
        guard let preferences else { return }
        let muted = preferences.audioMuted
        musicPlayer?.volume = muted ? 0 : Float(preferences.masterVolume * preferences.musicVolume)
        if muted { musicPlayer?.pause() } else if isActive { playMusicIfNeeded() }
    }

    func play(_ event: AudioEvent, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard isActive, let preferences, !preferences.audioMuted,
              gate.accept(event, at: now) else { return }
        let volume = Float(preferences.masterVolume * preferences.soundEffectsVolume)
        guard volume > 0 else { return }
        guard let player = try? AVAudioPlayer(data: Self.makeTone(frequency: event.frequency, duration: event.duration)) else { return }
        player.volume = volume
        player.prepareToPlay()
        player.play()
        effects.append(player)
        effects.removeAll { !$0.isPlaying }
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func playMusicIfNeeded() {
        guard let preferences, !preferences.audioMuted, musicPlayer?.isPlaying != true else { return }
        guard let player = try? AVAudioPlayer(data: Self.makeMusicLoop()) else { return }
        player.numberOfLoops = -1
        player.volume = Float(preferences.masterVolume * preferences.musicVolume)
        player.prepareToPlay()
        player.play()
        musicPlayer = player
    }

    private static func makeTone(frequency: Double, duration: Double) -> Data {
        makeWAV(sampleCount: max(1, Int(44_100 * duration))) { index in
            let time = Double(index) / 44_100
            let envelope = min(1, time * 50) * min(1, (duration - time) * 18)
            return sin(2 * .pi * frequency * time) * envelope * 0.35
        }
    }

    private static func makeMusicLoop() -> Data {
        let duration = 4.0
        let notes = [261.63, 329.63, 392.0, 523.25]
        return makeWAV(sampleCount: Int(44_100 * duration)) { index in
            let time = Double(index) / 44_100
            let note = notes[Int(time * 2) % notes.count]
            let envelope = 0.5 + 0.5 * sin(2 * .pi * time / duration)
            return (sin(2 * .pi * note * time) + 0.35 * sin(2 * .pi * note * 2 * time)) * envelope * 0.08
        }
    }

    private static func makeWAV(sampleCount: Int, sample: (Int) -> Double) -> Data {
        var pcm = Data(capacity: sampleCount * 2)
        for index in 0..<sampleCount {
            let value = Int16(max(-1, min(1, sample(index))) * Double(Int16.max))
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { pcm.append(contentsOf: $0) }
        }
        var data = Data()
        data.append(contentsOf: [UInt8(ascii: "R"), UInt8(ascii: "I"), UInt8(ascii: "F"), UInt8(ascii: "F")])
        data.appendLittleEndian(UInt32(36 + pcm.count))
        data.append(contentsOf: [UInt8(ascii: "W"), UInt8(ascii: "A"), UInt8(ascii: "V"), UInt8(ascii: "E")])
        data.append(contentsOf: [UInt8(ascii: "f"), UInt8(ascii: "m"), UInt8(ascii: "t"), UInt8(ascii: " ")])
        data.appendLittleEndian(UInt32(16))
        data.appendLittleEndian(UInt16(1))
        data.appendLittleEndian(UInt16(1))
        data.appendLittleEndian(UInt32(44_100))
        data.appendLittleEndian(UInt32(44_100 * 2))
        data.appendLittleEndian(UInt16(2))
        data.appendLittleEndian(UInt16(16))
        data.append(contentsOf: [UInt8(ascii: "d"), UInt8(ascii: "a"), UInt8(ascii: "t"), UInt8(ascii: "a")])
        data.appendLittleEndian(UInt32(pcm.count))
        data.append(pcm)
        return data
    }
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var value = value.littleEndian
        Swift.withUnsafeBytes(of: &value) { append(contentsOf: $0) }
    }
}
