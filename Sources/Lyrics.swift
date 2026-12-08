import UIKit
import AVFoundation

/// Letra de una canción. Si está sincronizada, cada línea trae su tiempo.
struct Lyrics: Codable {
    struct Line: Codable { var time: Double?; var text: String }
    var lines: [Line]
    var synced: Bool
    var source: String

    /// Índice de la línea que toca en el segundo `t`.
    func index(at t: Double) -> Int? {
        guard synced else { return nil }
        var found: Int?
        for (i, l) in lines.enumerated() {
            guard let lt = l.time else { continue }
            if lt <= t + 0.15 { found = i } else { break }
        }
        return found
    }

    /// Lee formato LRC: [mm:ss.xx] texto (admite varias marcas por línea y [offset:]).
    static func parseLRC(_ text: String, source: String) -> Lyrics? {
        var out: [Line] = []
        var offset = 0.0
        for raw in text.components(separatedBy: .newlines) {
            var line = Substring(raw)
            var times: [Double] = []
            while line.hasPrefix("[") , let close = line.firstIndex(of: "]") {
                let tag = line[line.index(after: line.startIndex)..<close]
                line = line[line.index(after: close)...]
                if tag.lowercased().hasPrefix("offset:") {
                    offset = (Double(tag.dropFirst(7).trimmingCharacters(in: .whitespaces)) ?? 0) / 1000
                    continue
                }
                let parts = tag.split(separator: ":")
                if parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1].replacingOccurrences(of: ",", with: ".")) {
                    times.append(m * 60 + s)
                }
            }
            let txt = line.trimmingCharacters(in: .whitespaces)
            for t in times { out.append(Line(time: max(t - offset, 0), text: txt)) }
        }
        guard !out.isEmpty else { return nil }
        out.sort { ($0.time ?? 0) < ($1.time ?? 0) }
        return Lyrics(lines: out, synced: true, source: source)
    }

    static func plain(_ text: String, source: String) -> Lyrics? {
        let lines = text.components(separatedBy: .newlines).map { Line(time: nil, text: $0.trimmingCharacters(in: .whitespaces)) }
        guard lines.contains(where: { !$0.text.isEmpty }) else { return nil }
        return Lyrics(lines: lines, synced: false, source: source)
    }
}

/// Busca letras: guardadas, archivo .lrc junto a la canción, LRCLIB (internet) y letra incrustada.
final class LyricsStore {
    static let shared = LyricsStore()
    private let dir: URL
    private let queue = DispatchQueue(label: "musicvox.lyrics", qos: .userInitiated)

    private init() {
        dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func cacheURL(_ id: String) -> URL {
        let safe = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? String(id.hashValue)
        return dir.appendingPathComponent(String(safe.suffix(120)) + ".json")
    }

    func lyrics(for t: Track, forceOnline: Bool = false, completion: @escaping (Lyrics?) -> Void) {
        queue.async {
            if !forceOnline, let d = try? Data(contentsOf: self.cacheURL(t.id)), let l = try? JSONDecoder().decode(Lyrics.self, from: d) {
                DispatchQueue.main.async { completion(l.lines.isEmpty ? nil : l) }
                return
            }
            // .lrc junto al archivo
            if !forceOnline, case .file(let url) = t.source {
                let lrc = url.deletingPathExtension().appendingPathExtension("lrc")
                if let text = try? String(contentsOf: lrc, encoding: .utf8), let l = Lyrics.parseLRC(text, source: "Archivo .lrc") {
                    self.store(l, t.id); DispatchQueue.main.async { completion(l) }; return
                }
            }
            let embedded = self.embedded(t)
            self.lrclib(t) { online in
                var result = online
                if result == nil || (result?.synced == false && embedded != nil) { result = embedded ?? online }
                if let r = result { self.store(r, t.id) }
                DispatchQueue.main.async { completion(result) }
            }
        }
    }

    func remove(_ t: Track) { try? FileManager.default.removeItem(at: cacheURL(t.id)) }

    private func store(_ l: Lyrics, _ id: String) {
        if let d = try? JSONEncoder().encode(l) { try? d.write(to: cacheURL(id), options: .atomic) }
    }

    private func embedded(_ t: Track) -> Lyrics? {
        switch t.source {
        case .synced(let item):
            if let text = item.lyrics { return Lyrics.parseLRC(text, source: "iTunes") ?? Lyrics.plain(text, source: "iTunes") }
        case .cloud:
            if let url = t.playableURL, let text = AVURLAsset(url: url).lyrics { return Lyrics.parseLRC(text, source: "Archivo") ?? Lyrics.plain(text, source: "Archivo") }
        case .file(let url):
            if let text = AVURLAsset(url: url).lyrics { return Lyrics.parseLRC(text, source: "Archivo") ?? Lyrics.plain(text, source: "Archivo") }
        }
        return nil
    }

    private func lrclib(_ t: Track, completion: @escaping (Lyrics?) -> Void) {
        guard t.artist != "Artista desconocido" else { completion(nil); return }
        var c = URLComponents(string: "https://lrclib.net/api/get")
        c?.queryItems = [URLQueryItem(name: "track_name", value: t.title), URLQueryItem(name: "artist_name", value: t.artist),
                         URLQueryItem(name: "album_name", value: t.album), URLQueryItem(name: "duration", value: "\(Int(t.duration.rounded()))")]
        guard let u = c?.url else { completion(nil); return }
        fetch(u) { obj in
            if let d = obj as? [String: Any], let l = LyricsStore.fromLRCLIB(d) { completion(l); return }
            // Búsqueda más amplia si no hubo coincidencia exacta.
            var s = URLComponents(string: "https://lrclib.net/api/search")
            s?.queryItems = [URLQueryItem(name: "track_name", value: t.title), URLQueryItem(name: "artist_name", value: t.artist)]
            guard let su = s?.url else { completion(nil); return }
            self.fetch(su) { obj in
                let list = obj as? [[String: Any]] ?? []
                let close = list.filter { abs(($0["duration"] as? Double ?? 0) - t.duration) < 5 || t.duration == 0 }
                let best = close.first { ($0["syncedLyrics"] as? String)?.isEmpty == false } ?? close.first ?? list.first
                completion(best.flatMap { LyricsStore.fromLRCLIB($0) })
            }
        }
    }

    private static func fromLRCLIB(_ d: [String: Any]) -> Lyrics? {
        if let s = d["syncedLyrics"] as? String, let l = Lyrics.parseLRC(s, source: "LRCLIB") { return l }
        if let p = d["plainLyrics"] as? String { return Lyrics.plain(p, source: "LRCLIB") }
        return nil
    }

    private func fetch(_ url: URL, completion: @escaping (Any?) -> Void) {
        var r = URLRequest(url: url, timeoutInterval: 12)
        r.setValue("MusicVox/1.0 (iOS; uso personal)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: r) { data, _, _ in
            completion(data.flatMap { try? JSONSerialization.jsonObject(with: $0) })
        }.resume()
    }
}

/// Vista de letra para la pantalla Reproduciendo: resalta la línea actual y se mueve sola; tocar una línea salta ahí.
final class LyricsView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let message = UILabel()
    private let retry = UIButton(type: .system)
    private var lyrics: Lyrics?
    private var currentLine: Int?
    private var trackID: String?
    private var userScrolledAt: TimeInterval = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.dataSource = self
        table.delegate = self
        table.showsVerticalScrollIndicator = false
        table.estimatedRowHeight = 44
        table.rowHeight = UITableView.automaticDimension
        table.register(UITableViewCell.self, forCellReuseIdentifier: "l")
        message.numberOfLines = 0
        message.textAlignment = .center
        message.font = Fonts.body(15)
        retry.setTitle("Buscar en internet otra vez", for: .normal)
        retry.titleLabel?.font = Fonts.body(14, .semibold)
        retry.addAction { [weak self] in self?.load(force: true) }
        let empty = UIStackView(arrangedSubviews: [message, retry])
        empty.axis = .vertical; empty.spacing = 10
        for v in [table, empty] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            table.leadingAnchor.constraint(equalTo: leadingAnchor), table.trailingAnchor.constraint(equalTo: trailingAnchor),
            table.topAnchor.constraint(equalTo: topAnchor), table.bottomAnchor.constraint(equalTo: bottomAnchor),
            empty.centerYAnchor.constraint(equalTo: centerYAnchor),
            empty.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12), empty.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        ])
        // Difumina arriba y abajo.
        let fade = CAGradientLayer()
        fade.colors = [UIColor.clear.cgColor, UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
        fade.locations = [0, 0.12, 0.88, 1]
        layer.mask = fade
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.mask?.frame = bounds
        let pad = bounds.height * 0.4
        table.contentInset = UIEdgeInsets(top: pad, left: 0, bottom: pad, right: 0)
    }

    func show(_ track: Track?) {
        guard track?.id != trackID else { return }
        trackID = track?.id
        load(force: false)
    }

    private func load(force: Bool) {
        lyrics = nil; currentLine = nil
        table.reloadData()
        let theme = Theme.current
        message.textColor = theme.fg2
        retry.tintColor = theme.accentText
        retry.isHidden = true
        guard let id = trackID, let t = PlayerEngine.shared.current, t.id == id else { message.text = ""; return }
        message.text = "Buscando letra…"
        LyricsStore.shared.lyrics(for: t, forceOnline: force) { [weak self] l in
            guard let self = self, self.trackID == id else { return }
            self.lyrics = l
            self.message.text = l == nil ? "No encontré la letra de esta canción." : ""
            self.retry.isHidden = l != nil
            self.table.reloadData()
            self.update(time: PlayerEngine.shared.currentTime)
        }
    }

    func update(time: Double) {
        guard let l = lyrics, l.synced else { return }
        let i = l.index(at: time)
        guard i != currentLine else { return }
        let old = currentLine
        currentLine = i
        var paths: [IndexPath] = []
        if let o = old, o < l.lines.count { paths.append(IndexPath(row: o, section: 0)) }
        if let n = i { paths.append(IndexPath(row: n, section: 0)) }
        UIView.performWithoutAnimation { table.reloadRows(at: paths, with: .none) }
        if let n = i, CACurrentMediaTime() - userScrolledAt > 3 {
            table.scrollToRow(at: IndexPath(row: n, section: 0), at: .middle, animated: true)
        }
    }

    func applyTheme() { table.reloadData(); message.textColor = Theme.current.fg2; retry.tintColor = Theme.current.accentText }

    func numberOfSections(in tableView: UITableView) -> Int { 1 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { lyrics?.lines.count ?? 0 }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "l", for: indexPath)
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        let theme = Theme.current
        let l = lyrics?.lines[indexPath.row]
        let isCurrent = indexPath.row == currentLine
        let synced = lyrics?.synced ?? false
        cell.textLabel?.text = (l?.text.isEmpty ?? true) ? "♪" : l?.text
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.font = synced ? Fonts.body(isCurrent ? 22 : 19, .bold) : Fonts.body(17, .medium)
        cell.textLabel?.textColor = !synced ? theme.fg : (isCurrent ? theme.fg : theme.fg.withAlphaComponent(0.35))
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if let t = lyrics?.lines[indexPath.row].time {
            PlayerEngine.shared.seek(to: t)
            userScrolledAt = 0
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { userScrolledAt = CACurrentMediaTime() }
}
