import UIKit
import AVFoundation
import MediaPlayer

/// Reproductor de MusicVox.
/// - Motor propio (AVAudioEngine) para archivos y canciones de iTunes sin DRM: ecualizador, sin pausas, fundido,
///   volumen parejo, velocidad y tono, y la energía real que mueve los fondos.
/// - Canciones con DRM (o que no se pudieron abrir): reproductor del sistema, sin efectos.
final class PlayerEngine: NSObject {
    static let shared = PlayerEngine()
    static let changed = Notification.Name("MusicVoxPlayerChanged")
    static let progress = Notification.Name("MusicVoxPlayerProgress")

    enum Repeat { case off, all, one }

    private(set) var queue: [Track] = []
    private(set) var index = 0
    private(set) var isPlaying = false
    private(set) var isLoading = false
    private(set) var shuffle = false
    private(set) var repeatMode: Repeat = .off
    private var originalQueue: [Track] = []

    // Temporizador para dormir
    private(set) var sleepDate: Date?
    private(set) var sleepAtTrackEnd = false

    // Reproductor del sistema (DRM)
    private let systemPlayer = MPMusicPlayerController.applicationQueuePlayer
    private(set) var usingSystem = false
    private var systemStarted = false
    private var systemLastTime: TimeInterval = 0
    private var stallSince: CFTimeInterval?     // la canción ya llegó al final y nada arrancó
    private var prepareFailedIndex: Int?
    private var silentSince: CFTimeInterval?     // dice que suena pero el audio no avanza
    private var lastPosition: TimeInterval = -1

    // Motor propio
    private let engine = AVAudioEngine()
    private let nodes = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private let inputs = [AVAudioMixerNode(), AVAudioMixerNode()]   // convierten el formato de cada archivo
    private let gains = [AVAudioUnitEQ(numberOfBands: 0), AVAudioUnitEQ(numberOfBands: 0)]
    private let bus = AVAudioMixerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let eq = AVAudioUnitEQ(numberOfBands: 10)

    private struct Deck {
        var track: Track?
        var file: AVAudioFile?
        var startFrame: AVAudioFramePosition = 0
        var generation = 0
        var startHost: UInt64 = 0      // cuándo empieza a sonar (solo para la siguiente preparada)
    }
    private var decks = [Deck(), Deck()]
    private var active = 0
    private var preparedIndex: Int?     // índice en la cola de la canción lista en el otro deck
    private var preparing = false
    private var fadingDeck: Int?
    private var fadeStartHost: UInt64 = 0
    private var loadToken = 0
    private var ticker: Timer?
    private var lastTick = CACurrentMediaTime()

    /// Energía de la música (0…1) para los fondos reactivos. nil si no hay audio del motor propio sonando.
    var visualEnergy: Double? { (isPlaying && !usingSystem) ? energyValue : nil }
    /// Energía de agudos (platillos, voces brillantes), 0…1. nil si no hay audio del motor propio.
    var visualTreble: Double? { (isPlaying && !usingSystem) ? trebleValue : nil }
    private var trebleValue: Double = 0
    private var treblePeak: Float = 0.01
    private var lastSample: Float = 0
    private var energyValue: Double = 0
    private var energyPeak: Float = 0.02
    private var lowpass: Float = 0

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }

    var currentTime: TimeInterval {
        if usingSystem { return systemPlayer.currentPlaybackTime.isFinite ? systemPlayer.currentPlaybackTime : 0 }
        return position(of: active)
    }

    var duration: TimeInterval {
        if !usingSystem, let f = decks[active].file { return Double(f.length) / f.processingFormat.sampleRate }
        return current?.duration ?? 0
    }

    private override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        setupEngine()
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(routeChanged(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(engineConfigChanged), name: .AVAudioEngineConfigurationChange, object: engine)
        NotificationCenter.default.addObserver(self, selector: #selector(applyAudioSettings), name: AudioSettings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(loudnessMeasured), name: Loudness.measured, object: nil)
        setupRemoteCommands()
        let t = Timer(timeInterval: 0.05, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    // MARK: - Motor

    private func setupEngine() {
        for n in nodes { engine.attach(n) }
        for m in inputs { engine.attach(m) }
        for g in gains { engine.attach(g) }
        engine.attach(bus); engine.attach(timePitch); engine.attach(eq)
        let fmt = engine.mainMixerNode.outputFormat(forBus: 0)
        for i in 0..<2 {
            engine.connect(nodes[i], to: inputs[i], format: fmt)
            engine.connect(inputs[i], to: gains[i], format: fmt)
            engine.connect(gains[i], to: bus, fromBus: 0, toBus: AVAudioNodeBus(i), format: fmt)
        }
        engine.connect(bus, to: timePitch, format: fmt)
        engine.connect(timePitch, to: eq, format: fmt)
        engine.connect(eq, to: engine.mainMixerNode, format: fmt)
        for (i, b) in eq.bands.enumerated() {
            b.filterType = i == 0 ? .lowShelf : (i == 9 ? .highShelf : .parametric)
            b.frequency = EQPreset.frequencies[i]
            b.bandwidth = 1.0
            b.bypass = false
        }
        bus.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buffer, _ in self?.analyze(buffer) }
        applyAudioSettings()
        engine.prepare()
    }

    @objc private func applyAudioSettings() {
        let s = AudioSettings.shared
        for (i, g) in s.currentGains.enumerated() where i < eq.bands.count { eq.bands[i].gain = g }
        timePitch.rate = Float(s.speed)
        timePitch.pitch = Float(s.pitch * 100)
        // Sin cambios de velocidad/tono ni ecualización, se saltan esos procesos (ahorra CPU en equipos viejos).
        timePitch.bypass = abs(s.speed - 1) < 0.001 && abs(s.pitch) < 0.01
        eq.bypass = s.currentGains.allSatisfy { $0 == 0 }
        for i in 0..<2 { gains[i].globalGain = gainFor(decks[i].track) }
        updateNowPlaying()
    }

    @objc private func loudnessMeasured() { for i in 0..<2 { gains[i].globalGain = gainFor(decks[i].track) } }

    private func startEngineIfNeeded() {
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
    }

    /// Energía de graves con ganancia automática: sube rápido en cada golpe y baja despacio.
    private func analyze(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData?[0] else { return }
        let n = Int(buffer.frameLength)
        guard n > 0 else { return }
        var lp = lowpass, sum: Float = 0, hsum: Float = 0, prev = lastSample
        for i in 0..<n {
            let x = data[i]
            lp += 0.04 * (x - lp)
            sum += lp * lp
            // Diferencia entre muestras: deja pasar sobre todo los agudos.
            let h = x - prev
            hsum += h * h
            prev = x
        }
        lowpass = lp
        lastSample = prev
        let hrms = sqrt(hsum / Float(n))
        treblePeak = max(treblePeak * 0.996, hrms, 0.005)
        let ht = Double(min(hrms / treblePeak, 1))
        // Los destellos suben al instante y se apagan rápido.
        trebleValue = ht > trebleValue ? ht : trebleValue + (ht - trebleValue) * 0.35
        let rms = sqrt(sum / Float(n))
        energyPeak = max(energyPeak * 0.997, rms, 0.02)
        let target = Double(min(rms / energyPeak, 1))
        let e = energyValue
        energyValue = target > e ? e + (target - e) * 0.8 : e + (target - e) * 0.15
    }

    private func position(of deck: Int) -> TimeInterval {
        guard let f = decks[deck].file else { return 0 }
        let sr = f.processingFormat.sampleRate
        var frame = decks[deck].startFrame
        if let nt = nodes[deck].lastRenderTime, let pt = nodes[deck].playerTime(forNodeTime: nt), pt.sampleTime > 0 {
            frame += pt.sampleTime
        }
        return min(Double(frame) / sr, Double(f.length) / sr)
    }

    private func gainFor(_ track: Track?) -> Float {
        guard AudioSettings.shared.normalize, let t = track, let db = Loudness.cached(t.id) else { return 0 }
        return Float(min(max(-14 - db, -12), 6))
    }

    /// Prepara un deck con una canción: abre el archivo, ajusta formato y volumen. Devuelve false si no se pudo.
    private func load(_ track: Track, url: URL, into deck: Int, from seconds: TimeInterval) -> Bool {
        guard let file = try? AVAudioFile(forReading: url) else { return false }
        let node = nodes[deck]
        decks[deck].generation += 1
        node.stop()
        if !engine.outputConnectionPoints(for: node, outputBus: 0).isEmpty {
            engine.disconnectNodeOutput(node)
        }
        engine.connect(node, to: inputs[deck], format: file.processingFormat)
        let sr = file.processingFormat.sampleRate
        let start = AVAudioFramePosition(max(0, min(seconds * sr, Double(file.length) - 1)))
        decks[deck].file = file
        decks[deck].track = track
        decks[deck].startFrame = start
        gains[deck].globalGain = gainFor(track)
        let frames = AVAudioFrameCount(max(file.length - start, 1))
        let gen = decks[deck].generation
        node.scheduleSegment(file, startingFrame: start, frameCount: frames, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async { self?.deckFinished(deck, generation: gen) }
        }
        return true
    }

    private func stopDeck(_ deck: Int) {
        decks[deck].generation += 1
        nodes[deck].stop()
        decks[deck] = Deck(track: nil, file: nil, startFrame: 0, generation: decks[deck].generation, startHost: 0)
    }

    private func cancelPrepared() {
        if preparedIndex != nil || preparing { stopDeck(1 - active) }
        preparedIndex = nil
        preparing = false
        if let f = fadingDeck { stopDeck(f); fadingDeck = nil }
        nodes[active].volume = 1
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

    /// Agrega canciones justo después de la actual.
    func playNext(_ tracks: [Track]) {
        guard !queue.isEmpty else { play(tracks); return }
        cancelPrepared()
        queue.insert(contentsOf: tracks, at: index + 1)
        originalQueue.append(contentsOf: tracks)
        post()
    }

    /// Agrega canciones al final de la cola.
    func enqueue(_ tracks: [Track]) {
        guard !queue.isEmpty else { play(tracks); return }
        cancelPrepared()
        queue.append(contentsOf: tracks)
        originalQueue.append(contentsOf: tracks)
        post()
    }

    func togglePlay() { isPlaying ? pause() : resume() }

    func pause() {
        if usingSystem { systemPlayer.pause() } else {
            cancelPrepared()
            engine.pause()
        }
        isPlaying = false
        updateNowPlaying(); post()
    }

    func resume() {
        guard current != nil else { return }
        if usingSystem {
            try? AVAudioSession.sharedInstance().setActive(true)
            systemPlayer.play()
        } else if decks[active].file == nil {
            startCurrent(); return
        } else {
            startEngineIfNeeded()
            nodes[active].play()
        }
        isPlaying = true
        updateNowPlaying(); post()
    }

    func next() {
        guard !queue.isEmpty else { return }
        if index + 1 < queue.count { index += 1 }
        else if repeatMode != .off { index = 0 }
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

    func remove(at i: Int) {
        guard queue.indices.contains(i), i != index else { return }
        cancelPrepared()
        queue.remove(at: i)
        if i < index { index -= 1 }
        post()
    }

    func move(from a: Int, to b: Int) {
        guard queue.indices.contains(a), queue.indices.contains(b), a != b else { return }
        cancelPrepared()
        let cur = current
        let t = queue.remove(at: a)
        queue.insert(t, at: b)
        if let c = cur { index = queue.firstIndex { $0 === c } ?? index }
        post()
    }

    func seek(to time: TimeInterval) {
        if usingSystem {
            systemPlayer.currentPlaybackTime = time
        } else if let t = decks[active].track, let url = decks[active].file?.url {
            cancelPrepared()
            _ = load(t, url: url, into: active, from: time)
            if isPlaying { startEngineIfNeeded(); nodes[active].play() }
        }
        updateNowPlaying()
        NotificationCenter.default.post(name: PlayerEngine.progress, object: nil)
    }

    func toggleShuffle() {
        cancelPrepared()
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
        cancelPrepared()
        switch repeatMode { case .off: repeatMode = .all; case .all: repeatMode = .one; case .one: repeatMode = .off }
        post()
    }

    func setSleepTimer(minutes: Int?) {
        sleepAtTrackEnd = false
        sleepDate = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) }
        post()
    }

    func setSleepAtTrackEnd() {
        sleepDate = nil
        sleepAtTrackEnd = true
        post()
    }

    // MARK: - Interno

    private var nextIndex: Int? {
        if repeatMode == .one { return index }
        if index + 1 < queue.count { return index + 1 }
        return repeatMode == .all && !queue.isEmpty ? 0 : nil
    }

    private func startCurrent() {
        guard let t = current else { return }
        loadToken += 1
        let token = loadToken
        cancelPrepared()
        stopDeck(active)
        stallSince = nil
        silentSince = nil
        lastPosition = -1
        prepareFailedIndex = nil
        systemLastTime = 0
        if usingSystem { systemPlayer.stop(); usingSystem = false }
        isPlaying = true
        isLoading = true
        PlayStats.shared.trackChanged(t)
        post()
        AudioFileResolver.shared.resolve(t) { [weak self] url in
            guard let self = self, token == self.loadToken else { return }
            self.isLoading = false
            if let url = url, self.load(t, url: url, into: self.active, from: 0) {
                self.startEngineIfNeeded()
                self.nodes[self.active].volume = 1
                self.nodes[self.active].play()
            } else if let item = t.mediaItem {
                self.usingSystem = true
                self.systemStarted = false
                self.systemPlayer.setQueue(with: MPMediaItemCollection(items: [item]))
                try? AVAudioSession.sharedInstance().setActive(true)
                self.systemPlayer.play()
            } else {
                self.next(); return
            }
            self.updateNowPlaying()
            self.post()
        }
    }

    private func deckFinished(_ deck: Int, generation: Int) {
        guard decks[deck].generation == generation else { return }
        if deck == fadingDeck { stopDeck(deck); fadingDeck = nil; return }
        guard deck == active, !usingSystem else { return }
        if preparedIndex != nil {
            // La siguiente ya estaba programada; si por alguna razón no arrancó, el tick la pasa a activa.
            return
        }
        trackFinished()
    }

    private func trackFinished() {
        if sleepAtTrackEnd { sleepAtTrackEnd = false; pause(); seek(to: 0); return }
        guard let n = nextIndex else {
            isPlaying = false
            if usingSystem { systemPlayer.pause() }
            seek(to: 0)
            updateNowPlaying(); post(); return
        }
        index = n
        startCurrent()
    }

    /// Prepara la siguiente canción en el otro deck para que entre sin pausas o con fundido.
    private func prepareNext() {
        guard let n = nextIndex, !preparing, preparedIndex == nil else { return }
        let t = queue[n]
        let other = 1 - active
        preparing = true
        let token = loadToken
        AudioFileResolver.shared.resolve(t) { [weak self] url in
            guard let self = self, self.preparing, token == self.loadToken, self.isPlaying, !self.usingSystem else { return }
            self.preparing = false
            guard let url = url, self.load(t, url: url, into: other, from: 0) else { self.prepareFailedIndex = n; return } // se tocará al terminar la actual
            let remaining = max(self.duration - self.position(of: self.active), 0) / max(AudioSettings.shared.speed, 0.1)
            let xf = min(AudioSettings.shared.crossfade, max(remaining - 0.2, 0))
            let startIn = max(remaining - xf, 0.05)
            let host = mach_absolute_time() + AVAudioTime.hostTime(forSeconds: startIn)
            self.decks[other].startHost = host
            self.nodes[other].volume = xf > 0.05 ? 0 : 1
            self.nodes[other].play(at: AVAudioTime(hostTime: host))
            self.preparedIndex = n
        }
    }

    @objc private func tick() {
        let now = CACurrentMediaTime()
        let dt = now - lastTick
        lastTick = now
        if let d = sleepDate, Date() >= d { sleepDate = nil; pause() }
        guard isPlaying, current != nil else { return }
        if !isLoading { PlayStats.shared.listened(dt * (usingSystem ? 1 : AudioSettings.shared.speed)) }

        if usingSystem {
            let state = systemPlayer.playbackState
            if state == .playing { systemStarted = true }
            let t = systemPlayer.currentPlaybackTime.isFinite ? systemPlayer.currentPlaybackTime : 0
            let d = current?.duration ?? 0
            // El reproductor del sistema, al acabar, a veces solo se pausa y regresa al inicio.
            let reachedEnd = d > 0 && systemLastTime >= d - 1.5 && (t < 1 || state != .playing)
            if state == .playing { systemLastTime = t }
            if systemStarted && (state == .stopped || (state == .paused && systemPlayer.nowPlayingItem == nil) || reachedEnd) {
                systemStarted = false
                systemLastTime = 0
                trackFinished()
                return
            }
        } else if decks[active].file != nil {
            // Red de seguridad: si el motor o el deck se quedaron parados mientras el botón dice «sonando», se reanudan.
            let pos = position(of: active)
            let stuck = !isLoading && (!engine.isRunning || !nodes[active].isPlaying || abs(pos - lastPosition) < 0.0001) && duration - pos > 0.3
            lastPosition = pos
            if stuck {
                if let since = silentSince {
                    if now - since > 1.2 {
                        silentSince = nil
                        if let t = decks[active].track, let url = decks[active].file?.url {
                            cancelPrepared()
                            if !engine.isRunning { try? engine.start() }
                            _ = load(t, url: url, into: active, from: pos)
                            startEngineIfNeeded()
                            nodes[active].volume = 1
                            nodes[active].play()
                        }
                    }
                } else { silentSince = now }
            } else { silentSince = nil }
            let xf = AudioSettings.shared.crossfade
            let remaining = (duration - position(of: active)) / max(AudioSettings.shared.speed, 0.1)
            if preparedIndex == nil && !preparing && remaining <= xf + 3 && !sleepAtTrackEnd && prepareFailedIndex != nextIndex { prepareNext() }
            // Red de seguridad: si la canción ya terminó y la siguiente no entró, se arranca a mano.
            if preparedIndex == nil && !isLoading && remaining <= 0.05 {
                if let since = stallSince {
                    if now - since > 0.6 { stallSince = nil; trackFinished(); return }
                } else { stallSince = now }
            } else { stallSince = nil }

            let host = mach_absolute_time()
            if let n = preparedIndex, host >= decks[1 - active].startHost {
                // Cambio de deck: la siguiente ya suena.
                let old = active
                active = 1 - active
                preparedIndex = nil
                index = n
                if xf > 0.05 { fadingDeck = old; fadeStartHost = decks[active].startHost } else { stopDeck(old) }
                PlayStats.shared.trackChanged(queue[index])
                updateNowPlaying()
                post()
            }
            if let f = fadingDeck {
                let elapsed = AVAudioTime.seconds(forHostTime: host - min(fadeStartHost, host))
                let p = Float(min(elapsed / max(xf, 0.05), 1))
                nodes[f].volume = cos(p * .pi / 2)
                nodes[active].volume = sin(p * .pi / 2)
                if p >= 1 { stopDeck(f); fadingDeck = nil; nodes[active].volume = 1 }
            }
        }
        NotificationCenter.default.post(name: PlayerEngine.progress, object: nil)
    }

    @objc private func engineConfigChanged() {
        // Cambió la salida (audífonos, AirPlay…): se reanuda en la misma posición.
        let pos = currentTime
        let wasPlaying = isPlaying
        guard !usingSystem, let t = decks[active].track, let url = decks[active].file?.url else { return }
        cancelPrepared()
        _ = load(t, url: url, into: active, from: pos)
        if wasPlaying { startEngineIfNeeded(); nodes[active].play() }
    }

    @objc private func interrupted(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began { if isPlaying { pause() } }
        else if let o = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
                AVAudioSession.InterruptionOptions(rawValue: o).contains(.shouldResume) { resume() }
    }

    @objc private func routeChanged(_ n: Notification) {
        // Al desconectar audífonos se pausa, como en Música.
        guard let raw = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
        DispatchQueue.main.async { if self.isPlaying { self.pause() } }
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

    func updateNowPlaying() {
        guard let t = current else { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil; return }
        if usingSystem { return } // el reproductor del sistema publica su propia información
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: t.title,
            MPMediaItemPropertyArtist: t.artist,
            MPMediaItemPropertyAlbumTitle: t.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? AudioSettings.shared.speed : 0.0
        ]
        if let img = t.artwork(size: 600) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

/// Convierte una canción en un archivo que el motor pueda abrir.
/// Las de iTunes sin DRM (ipod-library://) se copian una vez a la caché, sin recomprimir cuando es posible.
final class AudioFileResolver {
    static let shared = AudioFileResolver()
    private let queue = DispatchQueue(label: "musicvox.resolver", qos: .userInitiated)
    private let cacheDir: URL
    private let maxCached = Settings.isLowEndDevice ? 25 : 60

    private init() {
        cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    func resolve(_ t: Track, completion: @escaping (URL?) -> Void) {
        switch t.source {
        case .file(let url):
            queue.async {
                if AudioSettings.shared.normalize { Loudness.analyzeIfNeeded(t.id, url: url) }
                DispatchQueue.main.async { completion(url) }
            }
        case .cloud(let f):
            CloudStore.shared.fetch(f) { url in
                if let url = url, AudioSettings.shared.normalize { Loudness.analyzeIfNeeded(t.id, url: url) }
                DispatchQueue.main.async { completion(url) }
            }
        case .synced(let item):
            guard !item.hasProtectedAsset, let asset = item.assetURL else { completion(nil); return }
            let key = "\(item.persistentID)"
            queue.async {
                let done: (URL?) -> Void = { url in
                    if let url = url, AudioSettings.shared.normalize { Loudness.analyzeIfNeeded(t.id, url: url) }
                    DispatchQueue.main.async { completion(url) }
                }
                for ext in ["m4a", "caf"] {
                    let f = self.cacheDir.appendingPathComponent("\(key).\(ext)")
                    if FileManager.default.fileExists(atPath: f.path) {
                        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: f.path)
                        done(f); return
                    }
                }
                self.export(AVURLAsset(url: asset), key: key, attempts: [
                    (AVAssetExportPresetPassthrough, .m4a, "m4a"),
                    (AVAssetExportPresetPassthrough, .caf, "caf"),
                    (AVAssetExportPresetAppleM4A, .m4a, "m4a")
                ], done: done)
            }
        }
    }

    private func export(_ asset: AVURLAsset, key: String, attempts: [(String, AVFileType, String)], done: @escaping (URL?) -> Void) {
        guard let (preset, type, ext) = attempts.first else { done(nil); return }
        let rest = Array(attempts.dropFirst())
        let out = cacheDir.appendingPathComponent("\(key).\(ext)")
        let tmp = cacheDir.appendingPathComponent("\(key).tmp.\(ext)")
        try? FileManager.default.removeItem(at: tmp)
        guard let session = AVAssetExportSession(asset: asset, presetName: preset), session.supportedFileTypes.contains(type) else {
            export(asset, key: key, attempts: rest, done: done); return
        }
        session.outputURL = tmp
        session.outputFileType = type
        session.exportAsynchronously {
            self.queue.async {
                if session.status == .completed, (try? FileManager.default.moveItem(at: tmp, to: out)) != nil {
                    self.trim()
                    done(out)
                } else {
                    try? FileManager.default.removeItem(at: tmp)
                    self.export(asset, key: key, attempts: rest, done: done)
                }
            }
        }
    }

    /// Deja solo las copias más recientes.
    private func trim() {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: cacheDir, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        guard files.count > maxCached else { return }
        let sorted = files.sorted {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return a < b
        }
        for f in sorted.prefix(files.count - maxCached) { try? fm.removeItem(at: f) }
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheDir)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }
}

/// Volumen promedio (RMS en dBFS) de cada canción, para el volumen parejo. Se mide una vez y se guarda.
enum Loudness {
    private static let key = "loudness"
    private static let lock = NSLock()
    private static var memo: [String: Double] = UserDefaults.standard.dictionary(forKey: key) as? [String: Double] ?? [:]

    static func cached(_ id: String) -> Double? {
        lock.lock(); defer { lock.unlock() }
        return memo[id]
    }

    private static let work = DispatchQueue(label: "musicvox.loudness", qos: .utility)
    static let measured = Notification.Name("MusicVoxLoudnessMeasured")

    /// Mide en segundo plano; la reproducción no espera a la medición.
    static func analyzeIfNeeded(_ id: String, url: URL) {
        if cached(id) != nil { return }
        work.async {
            measure(id, url: url)
            DispatchQueue.main.async { NotificationCenter.default.post(name: measured, object: id) }
        }
    }

    private static func measure(_ id: String, url: URL) {
        if cached(id) != nil { return }
        guard let file = try? AVAudioFile(forReading: url) else { return }
        let fmt = file.processingFormat
        let chunk: AVAudioFrameCount = 8192
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: chunk), file.length > 0 else { return }
        let step = max(AVAudioFramePosition(fmt.sampleRate * 4), AVAudioFramePosition(chunk))
        var sum: Double = 0, count: Double = 0
        var pos: AVAudioFramePosition = 0
        while pos < file.length {
            file.framePosition = pos
            do { try file.read(into: buf, frameCount: chunk) } catch { break }
            if let ch = buf.floatChannelData {
                let n = Int(buf.frameLength)
                for c in 0..<Int(fmt.channelCount) {
                    for i in 0..<n { let x = Double(ch[c][i]); sum += x * x }
                }
                count += Double(n * Int(fmt.channelCount))
            }
            pos += step
        }
        guard count > 0, sum > 0 else { return }
        let db = 10 * log10(sum / count)
        lock.lock()
        memo[id] = db
        let copy = memo
        lock.unlock()
        UserDefaults.standard.set(copy, forKey: key)
    }
}

func formatTime(_ t: TimeInterval) -> String {
    guard t.isFinite, t >= 0 else { return "0:00" }
    let s = Int(t.rounded(.down))
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
