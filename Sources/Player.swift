import UIKit
import AVFoundation
import MediaPlayer

/// Reproductor de MusicVox.
/// - Archivos propios y canciones sincronizadas sin DRM: AVPlayer (base para EQ, crossfade y velocidad en la 0.3).
/// - Canciones con DRM: reproductor del sistema, que es el único que puede tocarlas.
final class PlayerEngine: NSObject {
    static let shared = PlayerEngine()
    static let changed = Notification.Name("MusicVoxPlayerChanged")
    static let progress = Notification.Name("MusicVoxPlayerProgress")

    enum Repeat { case off, all, one }

    private(set) var queue: [Track] = []
    private(set) var index = 0
    private(set) var isPlaying = false
    private(set) var shuffle = false
    private(set) var repeatMode: Repeat = .off
    private var originalQueue: [Track] = []

    private let avPlayer = AVPlayer()
    private let systemPlayer = MPMusicPlayerController.applicationQueuePlayer
    private var usingSystem = false
    private var timeObserver: Any?
    private var pollTimer: Timer?
    private var systemStarted = false

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }

    var currentTime: TimeInterval {
        if usingSystem { return systemPlayer.currentPlaybackTime.isFinite ? systemPlayer.currentPlaybackTime : 0 }
        let s = avPlayer.currentTime().seconds
        return s.isFinite ? s : 0
    }

    var duration: TimeInterval {
        if !usingSystem, let d = avPlayer.currentItem?.duration.seconds, d.isFinite, d > 0 { return d }
        return current?.duration ?? 0
    }

    private override init() {
        super.init()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        NotificationCenter.default.addObserver(self, selector: #selector(itemEnded), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(routeChanged(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] _ in
            self?.tickProgress()
        }
        setupRemoteCommands()
    }

    // MARK: - Control

    func play(_ list: [Track], startAt: Int = 0, shuffled: Bool = false) {
        guard !list.isEmpty else { return }
        originalQueue = list
        shuffle = shuffled
        if shuffled {
            var rest = list
            let first = rest.remove(at: min(startAt, rest.count - 1))
            queue = [first] + rest.shuffled()
            index = 0
        } else {
            queue = list
            index = min(startAt, list.count - 1)
        }
        startCurrent()
    }

    func togglePlay() { isPlaying ? pause() : resume() }

    func pause() {
        if usingSystem { systemPlayer.pause() } else { avPlayer.pause() }
        isPlaying = false
        updateNowPlaying(); post()
    }

    func resume() {
        guard current != nil else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if usingSystem { systemPlayer.play() } else { avPlayer.play() }
        isPlaying = true
        updateNowPlaying(); post()
    }

    func next() {
        guard !queue.isEmpty else { return }
        if index + 1 < queue.count { index += 1 }
        else if repeatMode == .all { index = 0 }
        else { pause(); seek(to: 0); return }
        startCurrent()
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 || index == 0 { seek(to: 0); return }
        index -= 1
        startCurrent()
    }

    func jump(to i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i
        startCurrent()
    }

    func seek(to time: TimeInterval) {
        if usingSystem { systemPlayer.currentPlaybackTime = time }
        else { avPlayer.seek(to: CMTime(seconds: time, preferredTimescale: 600)) }
        updateNowPlaying()
        NotificationCenter.default.post(name: PlayerEngine.progress, object: nil)
    }

    func toggleShuffle() {
        guard let cur = current else { shuffle.toggle(); post(); return }
        shuffle.toggle()
        if shuffle {
            var rest = queue; rest.remove(at: index)
            queue = [cur] + rest.shuffled(); index = 0
        } else {
            queue = originalQueue
            index = queue.firstIndex { $0 === cur } ?? 0
        }
        post()
    }

    func cycleRepeat() {
        switch repeatMode { case .off: repeatMode = .all; case .all: repeatMode = .one; case .one: repeatMode = .off }
        post()
    }

    // MARK: - Interno

    private func startCurrent() {
        guard let t = current else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if let url = t.playableURL {
            if usingSystem { systemPlayer.stop(); stopPolling() }
            usingSystem = false
            avPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
            avPlayer.play()
        } else if let item = t.mediaItem {
            avPlayer.pause()
            avPlayer.replaceCurrentItem(with: nil)
            usingSystem = true
            systemStarted = false
            systemPlayer.setQueue(with: MPMediaItemCollection(items: [item]))
            systemPlayer.play()
            startPolling()
        } else {
            next(); return
        }
        isPlaying = true
        updateNowPlaying()
        post()
    }

    @objc private func itemEnded(_ n: Notification) {
        guard (n.object as? AVPlayerItem) === avPlayer.currentItem else { return }
        trackFinished()
    }

    private func trackFinished() {
        if repeatMode == .one { seek(to: 0); resume(); return }
        if index + 1 >= queue.count && repeatMode == .off {
            isPlaying = false
            seek(to: 0)
            if usingSystem { systemPlayer.pause() } else { avPlayer.pause() }
            post(); return
        }
        next()
    }

    /// El reproductor del sistema no avisa bien cuando acaba una canción; se revisa cada medio segundo.
    private func startPolling() {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self, self.usingSystem else { return }
            let state = self.systemPlayer.playbackState
            if state == .playing { self.systemStarted = true }
            if self.systemStarted && self.isPlaying && (state == .stopped || (state == .paused && self.systemPlayer.nowPlayingItem == nil)) {
                self.systemStarted = false
                self.trackFinished()
                return
            }
            self.tickProgress()
        }
    }

    private func stopPolling() { pollTimer?.invalidate(); pollTimer = nil }

    private func tickProgress() {
        NotificationCenter.default.post(name: PlayerEngine.progress, object: nil)
    }

    @objc private func interrupted(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began { isPlaying = false; post() }
        else if let o = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
                AVAudioSession.InterruptionOptions(rawValue: o).contains(.shouldResume) { resume() }
    }

    @objc private func routeChanged(_ n: Notification) {
        // Al desconectar audífonos se pausa, como en Música.
        guard let raw = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
        DispatchQueue.main.async { self.pause() }
    }

    private func post() { NotificationCenter.default.post(name: PlayerEngine.changed, object: nil) }

    // MARK: - Pantalla bloqueada y Centro de control

    private func setupRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in self?.resume(); return .success }
        c.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.togglePlay(); return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in self?.next(); return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in self?.previous(); return .success }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            if let e = e as? MPChangePlaybackPositionCommandEvent { self?.seek(to: e.positionTime) }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let t = current else { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil; return }
        if usingSystem { return } // el reproductor del sistema publica su propia información
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: t.title,
            MPMediaItemPropertyArtist: t.artist,
            MPMediaItemPropertyAlbumTitle: t.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let img = t.artwork(size: 600) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

func formatTime(_ t: TimeInterval) -> String {
    guard t.isFinite, t >= 0 else { return "0:00" }
    let s = Int(t.rounded(.down))
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
