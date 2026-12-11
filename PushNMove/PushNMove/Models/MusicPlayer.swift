import AVFoundation
import Foundation

/// Dynamic background music with two looping tracks. Switching tracks fades
/// the current one out and pauses it in place, so returning to it resumes
/// from where it stopped instead of restarting.
@MainActor
final class MusicPlayer {
    enum Track: String {
        case menu = "MenuMusic"
        case level = "LevelMusic"
    }

    static let shared = MusicPlayer()

    static let fadeOutDuration: TimeInterval = 0.6
    static let fadeInDuration: TimeInterval = 0.9

    private var players: [Track: AVAudioPlayer] = [:]
    private var pauseTasks: [Track: Task<Void, Never>] = [:]
    private(set) var currentTrack: Track?
    private var enabled = true
    private var volume: Float = 0.7
    private var appActive = true
    private var sessionConfigured = false

    /// Unit tests run inside the app; keep them silent.
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    private init() {}

    func configure(enabled: Bool, volume: Double) {
        self.enabled = enabled
        self.volume = Float(min(max(volume, 0), 1))
        if enabled {
            if let currentTrack { resume(currentTrack) }
        } else {
            for track in players.keys { fadeOutAndPause(track) }
        }
        if enabled, let currentTrack, let player = players[currentTrack], player.isPlaying {
            player.setVolume(self.volume, fadeDuration: 0.2)
        }
    }

    /// Makes `track` the active music. The other track pauses in place.
    func play(_ track: Track) {
        guard track != currentTrack else {
            if let currentTrack, players[currentTrack]?.isPlaying != true { resume(currentTrack) }
            return
        }
        if let previous = currentTrack { fadeOutAndPause(previous) }
        currentTrack = track
        resume(track)
    }

    func setAppActive(_ active: Bool) {
        appActive = active
        if active {
            if let currentTrack { resume(currentTrack) }
        } else {
            for player in players.values { player.pause() }
        }
    }

    private func resume(_ track: Track) {
        guard enabled, appActive, !isRunningTests, let player = player(for: track) else { return }
        pauseTasks[track]?.cancel()
        pauseTasks[track] = nil
        configureSessionIfNeeded()
        if !player.isPlaying {
            player.volume = 0
            player.play()
        }
        player.setVolume(volume, fadeDuration: Self.fadeInDuration)
    }

    private func fadeOutAndPause(_ track: Track) {
        guard let player = players[track], player.isPlaying else { return }
        player.setVolume(0, fadeDuration: Self.fadeOutDuration)
        pauseTasks[track]?.cancel()
        pauseTasks[track] = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.fadeOutDuration))
            guard !Task.isCancelled, let self else { return }
            // Only pause if this track did not become active again meanwhile.
            if self.currentTrack != track || !self.enabled {
                player.pause()
            }
            self.pauseTasks[track] = nil
        }
    }

    private func player(for track: Track) -> AVAudioPlayer? {
        if let existing = players[track] { return existing }
        guard let url = Bundle.main.url(forResource: track.rawValue, withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.numberOfLoops = -1
        player.prepareToPlay()
        players[track] = player
        return player
    }

    private func configureSessionIfNeeded() {
        guard !sessionConfigured else { return }
        sessionConfigured = true
        // Ambient: respects the silent switch and mixes with other audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }
}
