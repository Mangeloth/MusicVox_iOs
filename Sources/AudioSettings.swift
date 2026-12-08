import Foundation

/// Preset de ecualizador de 10 bandas (32 Hz … 16 kHz), ganancias en dB.
struct EQPreset {
    let id: String
    let name: String
    let gains: [Float]

    static let frequencies: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let labels = ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    static let all: [EQPreset] = [
        EQPreset(id: "flat", name: "Plano", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        EQPreset(id: "bass", name: "Graves +", gains: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0]),
        EQPreset(id: "treble", name: "Agudos +", gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6]),
        EQPreset(id: "vocal", name: "Voz", gains: [-2, -2, -1, 1, 3, 4, 3, 2, 0, -1]),
        EQPreset(id: "rock", name: "Rock", gains: [5, 4, 2, 0, -1, -1, 1, 3, 4, 4]),
        EQPreset(id: "pop", name: "Pop", gains: [-1, 0, 2, 3, 4, 3, 1, 0, -1, -1]),
        EQPreset(id: "edm", name: "Electrónica", gains: [6, 5, 2, 0, -1, 1, 0, 2, 4, 5]),
        EQPreset(id: "hiphop", name: "Hip-hop", gains: [6, 5, 3, 1, -1, -1, 1, 0, 2, 3]),
        EQPreset(id: "acoustic", name: "Acústico", gains: [3, 2, 1, 1, 2, 2, 3, 3, 2, 1]),
        EQPreset(id: "jazz", name: "Jazz", gains: [3, 2, 1, 2, -1, -1, 0, 1, 2, 3]),
        EQPreset(id: "classic", name: "Clásica", gains: [4, 3, 2, 1, -1, -1, 0, 2, 3, 4]),
        EQPreset(id: "night", name: "Noche", gains: [5, 4, 2, 0, 0, 0, 0, 1, 2, 3]),
        EQPreset(id: "custom", name: "Personal", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    ]
}

/// Ajustes del motor de audio, guardados en el dispositivo.
final class AudioSettings {
    static let shared = AudioSettings()
    static let changed = Notification.Name("MusicVoxAudioChanged")
    private let d = UserDefaults.standard

    private init() {
        d.register(defaults: ["eqOn": true, "eqPreset": "flat", "crossfade": 0.0, "normalize": true, "speed": 1.0, "pitch": 0.0,
                              "eqCustom": [Float](repeating: 0, count: 10)])
    }

    var eqOn: Bool { get { d.bool(forKey: "eqOn") } set { d.set(newValue, forKey: "eqOn"); notify() } }
    var presetID: String { get { d.string(forKey: "eqPreset") ?? "flat" } set { d.set(newValue, forKey: "eqPreset"); notify() } }
    var customGains: [Float] {
        get { (d.array(forKey: "eqCustom") as? [NSNumber])?.map { $0.floatValue } ?? [Float](repeating: 0, count: 10) }
        set { d.set(newValue, forKey: "eqCustom"); notify() }
    }
    /// Segundos de fundido entre canciones (0 = sin pausas, gapless).
    var crossfade: Double { get { d.double(forKey: "crossfade") } set { d.set(newValue, forKey: "crossfade"); notify() } }
    var normalize: Bool { get { d.bool(forKey: "normalize") } set { d.set(newValue, forKey: "normalize"); notify() } }
    /// 0.5 … 2.0
    var speed: Double { get { d.double(forKey: "speed") } set { d.set(newValue, forKey: "speed"); notify() } }
    /// Semitonos −6 … +6
    var pitch: Double { get { d.double(forKey: "pitch") } set { d.set(newValue, forKey: "pitch"); notify() } }

    var currentGains: [Float] {
        guard eqOn else { return [Float](repeating: 0, count: 10) }
        if presetID == "custom" { return customGains }
        return EQPreset.all.first { $0.id == presetID }?.gains ?? EQPreset.all[0].gains
    }

    private func notify() { NotificationCenter.default.post(name: AudioSettings.changed, object: nil) }
}
