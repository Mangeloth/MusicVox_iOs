import Foundation

/// Estadísticas de escucha guardadas en el dispositivo: reproducciones por canción y minutos por día.
final class PlayStats {
    static let shared = PlayStats()
    static let changed = Notification.Name("MusicVoxStatsChanged")

    struct Entry: Codable {
        var plays: Int = 0
        var seconds: Double = 0
        var last: Date?
        var title: String = ""
        var artist: String = ""
        var album: String = ""
    }

    private(set) var entries: [String: Entry] = [:]
    private(set) var daily: [String: Double] = [:]   // "yyyy-MM-dd" → segundos
    private var currentID: String?
    private var sessionSeconds: Double = 0
    private var sessionDuration: Double = 0
    private var counted = false
    private var dirty = false
    private let url: URL
    private let dayFormat: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
    }()

    private struct Stored: Codable { var entries: [String: Entry]; var daily: [String: Double] }

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("stats.json")
        if let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Stored.self, from: d) {
            entries = s.entries; daily = s.daily
        }
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.save() }
    }

    func trackChanged(_ t: Track) {
        currentID = t.id
        sessionSeconds = 0
        sessionDuration = t.duration
        counted = false
        var e = entries[t.id] ?? Entry()
        e.title = t.title; e.artist = t.artist; e.album = t.album
        entries[t.id] = e
    }

    /// Se llama mientras suena: suma tiempo y cuenta una reproducción al pasar 30 s o la mitad de la canción.
    func listened(_ seconds: Double) {
        guard let id = currentID, seconds > 0, seconds < 5 else { return }
        sessionSeconds += seconds
        entries[id]?.seconds += seconds
        let day = dayFormat.string(from: Date())
        daily[day, default: 0] += seconds
        if !counted && sessionSeconds >= min(30, max(sessionDuration * 0.5, 5)) {
            counted = true
            entries[id]?.plays += 1
            entries[id]?.last = Date()
            NotificationCenter.default.post(name: PlayStats.changed, object: nil)
        }
        dirty = true
    }

    func plays(_ id: String) -> Int { entries[id]?.plays ?? 0 }
    func lastPlayed(_ id: String) -> Date? { entries[id]?.last }

    func secondsSince(_ days: Int) -> Double {
        let cal = Calendar.current
        var total = 0.0
        for i in 0..<days {
            if let d = cal.date(byAdding: .day, value: -i, to: Date()) { total += daily[dayFormat.string(from: d)] ?? 0 }
        }
        return total
    }

    /// Minutos de cada uno de los últimos `days` días, del más antiguo al de hoy.
    func dailyMinutes(_ days: Int) -> [(Date, Double)] {
        let cal = Calendar.current
        return (0..<days).reversed().compactMap { i in
            guard let d = cal.date(byAdding: .day, value: -i, to: Date()) else { return nil }
            return (d, (daily[dayFormat.string(from: d)] ?? 0) / 60)
        }
    }

    var totalSeconds: Double { daily.values.reduce(0, +) }

    func reset() {
        entries = [:]; daily = [:]; dirty = true; save()
        NotificationCenter.default.post(name: PlayStats.changed, object: nil)
    }

    func save() {
        guard dirty else { return }
        dirty = false
        if let d = try? JSONEncoder().encode(Stored(entries: entries, daily: daily)) { try? d.write(to: url, options: .atomic) }
    }
}
