import UIKit

/// Datos propios de MusicVox encima de la biblioteca (capa solo de la app).
/// No modifica los archivos ni la biblioteca de iTunes: se guarda aparte y se puede restaurar.
final class MetadataStore {
    static let shared = MetadataStore()

    struct Override: Codable {
        var title: String?
        var artist: String?
        var album: String?
        var albumArtist: String?
        var genre: String?
        var year: Int?
        var trackNumber: Int?
        var cover: String?      // nombre del archivo en la carpeta de carátulas
    }

    private var items: [String: Override] = [:]
    private var coverMemo = NSCache<NSString, UIImage>()
    private let dir: URL
    private let coversDir: URL
    private let lock = NSLock()

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base
        coversDir = base.appendingPathComponent("covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: coversDir, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: base.appendingPathComponent("metadata.json")),
           let m = try? JSONDecoder().decode([String: Override].self, from: d) { items = m }
        coverMemo.countLimit = 40
    }

    func override(for id: String) -> Override? { lock.lock(); defer { lock.unlock() }; return items[id] }

    func apply(to t: Track) {
        guard let o = override(for: t.id) else { return }
        if let v = o.title { t.title = v }
        if let v = o.artist { t.artist = v }
        if let v = o.album { t.album = v }
        if let v = o.albumArtist { t.albumArtist = v }
        if let v = o.genre { t.genre = v }
        if let v = o.year { t.year = v }
        if let v = o.trackNumber { t.trackNumber = v }
        t.hasOverride = true
    }

    func cover(for id: String) -> UIImage? {
        guard let name = override(for: id)?.cover else { return nil }
        if let img = coverMemo.object(forKey: name as NSString) { return img }
        guard let img = UIImage(contentsOfFile: coversDir.appendingPathComponent(name).path) else { return nil }
        coverMemo.setObject(img, forKey: name as NSString)
        return img
    }

    /// Cambia los datos de varias canciones a la vez (un álbum, normalmente).
    func update(_ tracks: [Track], _ change: (inout Override, Track) -> Void) {
        lock.lock()
        for t in tracks {
            var o = items[t.id] ?? Override()
            change(&o, t)
            items[t.id] = o
        }
        lock.unlock()
        for t in tracks { apply(to: t) }
        save()
    }

    /// Guarda una carátula y la asigna a las canciones.
    func setCover(_ image: UIImage, for tracks: [Track]) {
        let side = min(max(image.size.width, image.size.height), 1200)
        let scale = side / max(image.size.width, image.size.height)
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: target).image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        guard let data = resized.jpegData(compressionQuality: 0.88) else { return }
        let name = UUID().uuidString + ".jpg"
        try? data.write(to: coversDir.appendingPathComponent(name), options: .atomic)
        update(tracks) { o, _ in o.cover = name }
        ArtworkCache.shared.clear()
    }

    /// Quita solo la carátula que MusicVox puso (vuelve la original).
    func removeCover(for tracks: [Track]) {
        update(tracks) { o, _ in o.cover = nil }
        ArtworkCache.shared.clear()
    }

    func hasCover(_ tracks: [Track]) -> Bool { tracks.contains { override(for: $0.id)?.cover != nil } }

    /// Quita todo lo que MusicVox agregó a estas canciones.
    func restore(_ tracks: [Track]) {
        lock.lock()
        for t in tracks { items[t.id] = nil }
        lock.unlock()
        save()
        ArtworkCache.shared.clear()
        LibraryStore.shared.invalidateFileCache()
        LibraryStore.shared.reload()
    }

    private func save() {
        lock.lock()
        let copy = items
        lock.unlock()
        if let d = try? JSONEncoder().encode(copy) { try? d.write(to: dir.appendingPathComponent("metadata.json"), options: .atomic) }
        // Borra carátulas que ya nadie usa.
        let used = Set(copy.values.compactMap { $0.cover })
        if let files = try? FileManager.default.contentsOfDirectory(atPath: coversDir.path) {
            for f in files where !used.contains(f) { try? FileManager.default.removeItem(at: coversDir.appendingPathComponent(f)) }
        }
    }
}

// MARK: - Búsqueda en internet (Deezer, iTunes, MusicBrainz, Discogs y Last.fm)

struct AlbumCandidate {
    enum Source: String { case deezer = "Deezer", itunes = "iTunes", musicbrainz = "MusicBrainz", discogs = "Discogs", lastfm = "Last.fm" }
    let source: Source
    /// País de la tienda de iTunes en la que apareció (solo iTunes).
    var region = ""
    var sourceLabel: String { region.isEmpty ? source.rawValue : "\(source.rawValue) \(region.uppercased())" }
    /// Qué tan seguido trae carátula esta fuente (para desempatar).
    var coverTrust: Int {
        switch source { case .itunes, .deezer: return 3; case .discogs: return 2; case .lastfm, .musicbrainz: return 1 }
    }
    let id: String
    let title: String
    let artist: String
    let year: Int
    let genre: String
    let trackCount: Int
    let thumbURL: URL?
    let coverURL: URL?
    var score: Double = 0
}

struct AlbumDetails {
    var genre: String
    var year: Int
    var tracks: [(disc: Int, number: Int, title: String)]
}

enum MetaSearch {
    private static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        c.httpAdditionalHeaders = ["User-Agent": "MusicVox/1.0 (iOS; uso personal)"]
        return URLSession(configuration: c)
    }()

    static func json(_ url: URL, completion: @escaping (Any?) -> Void) {
        session.dataTask(with: url) { data, _, _ in
            let obj = data.flatMap { try? JSONSerialization.jsonObject(with: $0) }
            DispatchQueue.main.async { completion(obj) }
        }.resume()
    }

    static func image(_ url: URL, completion: @escaping (UIImage?) -> Void) {
        session.dataTask(with: url) { data, _, _ in
            let img = data.flatMap { UIImage(data: $0) }
            DispatchQueue.main.async { completion(img) }
        }.resume()
    }

    private static func url(_ base: String, _ query: [String: String]) -> URL? {
        var c = URLComponents(string: base)
        c?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        return c?.url
    }

    // Claves opcionales (Ajustes › Fuentes de carátulas).
    static var discogsToken: String {
        get { UserDefaults.standard.string(forKey: "discogsToken") ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "discogsToken") }
    }
    static var lastfmKey: String {
        get { UserDefaults.standard.string(forKey: "lastfmKey") ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "lastfmKey") }
    }
    /// Tiendas de iTunes donde buscar además de la del equipo.
    static let itunesCountries = ["mx", "us", "es", "gb", "jp", "br", "ar", "de"]

    private static func clean(_ artist: String) -> String { artist == "Artista desconocido" ? "" : artist }

    /// Busca en todas las fuentes a la vez y ordena por parecido con lo que se busca.
    static func searchAlbums(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        var results: [AlbumCandidate] = []
        let lock = NSLock()
        let group = DispatchGroup()
        let add: ([AlbumCandidate]) -> Void = { list in lock.lock(); results += list; lock.unlock(); group.leave() }
        group.enter(); deezer(album: album, artist: artist, completion: add)
        group.enter(); itunesAll(album: album, artist: artist, completion: add)
        group.enter(); musicbrainz(album: album, artist: artist, completion: add)
        if !discogsToken.isEmpty { group.enter(); discogs(album: album, artist: artist, completion: add) }
        if !lastfmKey.isEmpty { group.enter(); lastfm(album: album, artist: artist, completion: add) }
        group.notify(queue: .main) {
            let scored = results.map { c -> AlbumCandidate in
                var c = c
                c.score = Similarity.score(album: album, artist: artist, candidate: c)
                return c
            }
            completion(scored.sorted { abs($0.score - $1.score) < 0.02 ? $0.coverTrust > $1.coverTrust : $0.score > $1.score })
        }
    }

    static func deezer(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        let artist = clean(artist)
        let q = artist.isEmpty ? album : "artist:\"\(artist)\" album:\"\(album)\""
        guard let u = url("https://api.deezer.com/search/album", ["q": q, "limit": "10"]) else { completion([]); return }
        json(u) { obj in
            let data = (obj as? [String: Any])?["data"] as? [[String: Any]] ?? []
            let list: [AlbumCandidate] = data.compactMap { d in
                guard let id = d["id"] else { return nil }
                return AlbumCandidate(source: .deezer, id: "\(id)", title: d["title"] as? String ?? "",
                                      artist: (d["artist"] as? [String: Any])?["name"] as? String ?? "",
                                      year: 0, genre: "", trackCount: d["nb_tracks"] as? Int ?? 0,
                                      thumbURL: (d["cover_medium"] as? String).flatMap(URL.init(string:)),
                                      coverURL: ((d["cover_xl"] as? String) ?? (d["cover_big"] as? String)).flatMap(URL.init(string:)))
            }
            if list.isEmpty && !artist.isEmpty {
                // Segundo intento, búsqueda libre (encuentra títulos escritos distinto).
                guard let u2 = url("https://api.deezer.com/search/album", ["q": "\(artist) \(album)", "limit": "10"]) else { completion([]); return }
                json(u2) { obj in
                    let data = (obj as? [String: Any])?["data"] as? [[String: Any]] ?? []
                    completion(data.compactMap { d in
                        guard let id = d["id"] else { return nil }
                        return AlbumCandidate(source: .deezer, id: "\(id)", title: d["title"] as? String ?? "",
                                              artist: (d["artist"] as? [String: Any])?["name"] as? String ?? "",
                                              year: 0, genre: "", trackCount: d["nb_tracks"] as? Int ?? 0,
                                              thumbURL: (d["cover_medium"] as? String).flatMap(URL.init(string:)),
                                              coverURL: ((d["cover_xl"] as? String) ?? (d["cover_big"] as? String)).flatMap(URL.init(string:)))
                    })
                }
                return
            }
            completion(list)
        }
    }

    /// iTunes en varias tiendas (muchos discos solo existen en un país). Quita repetidos.
    static func itunesAll(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        var countries = itunesCountries
        if let local = Locale.current.regionCode?.lowercased(), !countries.contains(local) { countries.insert(local, at: 0) }
        var all: [AlbumCandidate] = []
        let lock = NSLock()
        let group = DispatchGroup()
        for c in countries {
            group.enter()
            itunes(album: album, artist: artist, country: c) { list in lock.lock(); all += list; lock.unlock(); group.leave() }
        }
        group.notify(queue: .main) {
            var seen = Set<String>(), out: [AlbumCandidate] = []
            for c in all where !seen.contains(c.id) { seen.insert(c.id); out.append(c) }
            completion(out)
        }
    }

    static func itunes(album: String, artist: String, country: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        let artist = clean(artist)
        let term = artist.isEmpty ? album : "\(artist) \(album)"
        guard let u = url("https://itunes.apple.com/search", ["term": term, "entity": "album", "limit": "8", "country": country]) else { completion([]); return }
        json(u) { obj in
            let data = (obj as? [String: Any])?["results"] as? [[String: Any]] ?? []
            completion(data.compactMap { d in
                guard let id = d["collectionId"] else { return nil }
                let thumb = d["artworkUrl100"] as? String
                var c = AlbumCandidate(source: .itunes, id: "\(id)", title: d["collectionName"] as? String ?? "",
                                       artist: d["artistName"] as? String ?? "",
                                       year: Int(String((d["releaseDate"] as? String ?? "").prefix(4))) ?? 0,
                                       genre: d["primaryGenreName"] as? String ?? "", trackCount: d["trackCount"] as? Int ?? 0,
                                       thumbURL: thumb.flatMap(URL.init(string:)),
                                       coverURL: thumb.map { $0.replacingOccurrences(of: "100x100bb", with: "1200x1200bb") }.flatMap(URL.init(string:)))
                c.region = country
                return c
            })
        }
    }

    // MusicBrainz pide como máximo una consulta por segundo: se forman en fila.
    private static var mbNext = Date.distantPast
    private static let mbLock = NSLock()
    private static func mbJSON(_ u: URL, completion: @escaping (Any?) -> Void) {
        mbLock.lock()
        let start = max(Date(), mbNext)
        mbNext = start.addingTimeInterval(1.1)
        mbLock.unlock()
        DispatchQueue.main.asyncAfter(deadline: .now() + max(start.timeIntervalSinceNow, 0)) { json(u, completion: completion) }
    }

    private static func luceneEscape(_ s: String) -> String {
        var out = ""
        for ch in s { if "+-&|!(){}[]^\"~*?:\\/".contains(ch) { out.append("\\") }; out.append(ch) }
        return out
    }

    static func musicbrainz(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        let artist = clean(artist)
        var q = "releasegroup:\"\(luceneEscape(album))\""
        if !artist.isEmpty { q += " AND artist:\"\(luceneEscape(artist))\"" }
        guard let u = url("https://musicbrainz.org/ws/2/release-group/", ["query": q, "fmt": "json", "limit": "8"]) else { completion([]); return }
        mbJSON(u) { obj in
            let data = (obj as? [String: Any])?["release-groups"] as? [[String: Any]] ?? []
            completion(data.compactMap { d in
                guard let id = d["id"] as? String else { return nil }
                let credit = (d["artist-credit"] as? [[String: Any]])?.map { ($0["name"] as? String ?? "") + ($0["joinphrase"] as? String ?? "") }.joined() ?? ""
                return AlbumCandidate(source: .musicbrainz, id: id, title: d["title"] as? String ?? "", artist: credit,
                                      year: Int(String((d["first-release-date"] as? String ?? "").prefix(4))) ?? 0,
                                      genre: "", trackCount: 0,
                                      thumbURL: URL(string: "https://coverartarchive.org/release-group/\(id)/front-250"),
                                      coverURL: URL(string: "https://coverartarchive.org/release-group/\(id)/front-1200"))
            })
        }
    }

    static func discogs(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        let artist = clean(artist)
        var q = ["release_title": album, "type": "release", "per_page": "10", "token": discogsToken]
        if !artist.isEmpty { q["artist"] = artist }
        guard let u = url("https://api.discogs.com/database/search", q) else { completion([]); return }
        json(u) { obj in
            let data = (obj as? [String: Any])?["results"] as? [[String: Any]] ?? []
            completion(data.compactMap { d in
                guard let id = d["id"] else { return nil }
                let full = d["title"] as? String ?? ""
                var a = artist, t = full
                if let r = full.range(of: " - ") { a = String(full[..<r.lowerBound]); t = String(full[r.upperBound...]) }
                // Discogs agrega «(2)» a artistas con nombre repetido.
                if let r = a.range(of: " \\(\\d+\\)$", options: .regularExpression) { a.removeSubrange(r) }
                let cover = (d["cover_image"] as? String).flatMap(URL.init(string:))
                guard let c = cover, !c.absoluteString.contains("spacer.gif") else { return nil }
                return AlbumCandidate(source: .discogs, id: "\(id)", title: t, artist: a,
                                      year: Int(d["year"] as? String ?? "") ?? 0,
                                      genre: (d["style"] as? [String])?.first ?? (d["genre"] as? [String])?.first ?? "",
                                      trackCount: 0,
                                      thumbURL: (d["thumb"] as? String).flatMap(URL.init(string:)) ?? c, coverURL: c)
            })
        }
    }

    private static func lastfmImage(_ images: [[String: Any]]?) -> String? {
        let list = images ?? []
        let url = (list.first { $0["size"] as? String == "extralarge" } ?? list.last)?["#text"] as? String
        guard let u = url, !u.isEmpty, !u.contains("2a96cbd8b46e442fc41c2b86b821562f") else { return nil }
        return u
    }

    static func lastfm(album: String, artist: String, completion: @escaping ([AlbumCandidate]) -> Void) {
        let artist = clean(artist)
        guard let u = url("https://ws.audioscrobbler.com/2.0/", ["method": "album.search", "album": artist.isEmpty ? album : "\(artist) \(album)",
                                                              "api_key": lastfmKey, "format": "json", "limit": "10"]) else { completion([]); return }
        json(u) { obj in
            let data = (((obj as? [String: Any])?["results"] as? [String: Any])?["albummatches"] as? [String: Any])?["album"] as? [[String: Any]] ?? []
            completion(data.compactMap { d in
                guard let img = lastfmImage(d["image"] as? [[String: Any]]) else { return nil }
                let name = d["name"] as? String ?? "", art = d["artist"] as? String ?? ""
                return AlbumCandidate(source: .lastfm, id: art + "\u{1F}" + name, title: name, artist: art, year: 0, genre: "", trackCount: 0,
                                      thumbURL: URL(string: img), coverURL: URL(string: img.replacingOccurrences(of: "/300x300/", with: "/")))
            })
        }
    }

    static func details(_ c: AlbumCandidate, completion: @escaping (AlbumDetails) -> Void) {
        switch c.source {
        case .deezer:
            guard let u = URL(string: "https://api.deezer.com/album/\(c.id)") else { completion(AlbumDetails(genre: "", year: 0, tracks: [])); return }
            json(u) { obj in
                let d = obj as? [String: Any] ?? [:]
                let genre = (((d["genres"] as? [String: Any])?["data"] as? [[String: Any]])?.first?["name"] as? String) ?? ""
                let year = Int(String((d["release_date"] as? String ?? "").prefix(4))) ?? 0
                let list = ((d["tracks"] as? [String: Any])?["data"] as? [[String: Any]]) ?? []
                let tracks = list.enumerated().map { (i, t) in (disc: 1, number: i + 1, title: t["title"] as? String ?? "") }
                completion(AlbumDetails(genre: genre, year: year, tracks: tracks))
            }
        case .itunes:
            guard let u = url("https://itunes.apple.com/lookup", ["id": c.id, "entity": "song"]) else { completion(AlbumDetails(genre: c.genre, year: c.year, tracks: [])); return }
            json(u) { obj in
                let data = (obj as? [String: Any])?["results"] as? [[String: Any]] ?? []
                let tracks = data.filter { ($0["wrapperType"] as? String) == "track" }.map {
                    (disc: $0["discNumber"] as? Int ?? 1, number: $0["trackNumber"] as? Int ?? 0, title: $0["trackName"] as? String ?? "")
                }
                completion(AlbumDetails(genre: c.genre, year: c.year, tracks: tracks))
            }
        case .musicbrainz:
            guard let u = url("https://musicbrainz.org/ws/2/release", ["release-group": c.id, "inc": "recordings+genres", "fmt": "json", "limit": "1"]) else {
                completion(AlbumDetails(genre: "", year: c.year, tracks: [])); return
            }
            mbJSON(u) { obj in
                let rel = ((obj as? [String: Any])?["releases"] as? [[String: Any]])?.first ?? [:]
                let genre = ((rel["genres"] as? [[String: Any]])?.first?["name"] as? String)?.capitalized ?? ""
                var tracks: [(disc: Int, number: Int, title: String)] = []
                for (di, m) in ((rel["media"] as? [[String: Any]]) ?? []).enumerated() {
                    for t in (m["tracks"] as? [[String: Any]]) ?? [] {
                        tracks.append((disc: m["position"] as? Int ?? di + 1, number: t["position"] as? Int ?? 0, title: t["title"] as? String ?? ""))
                    }
                }
                completion(AlbumDetails(genre: genre, year: c.year, tracks: tracks))
            }
        case .discogs:
            guard let u = url("https://api.discogs.com/releases/\(c.id)", ["token": discogsToken]) else { completion(AlbumDetails(genre: c.genre, year: c.year, tracks: [])); return }
            json(u) { obj in
                let d = obj as? [String: Any] ?? [:]
                var n = 0
                let tracks = ((d["tracklist"] as? [[String: Any]]) ?? []).filter { ($0["type_"] as? String ?? "track") == "track" }.map { t -> (disc: Int, number: Int, title: String) in
                    n += 1
                    return (disc: 1, number: n, title: t["title"] as? String ?? "")
                }
                let year = d["year"] as? Int ?? c.year
                completion(AlbumDetails(genre: c.genre, year: year, tracks: tracks))
            }
        case .lastfm:
            guard let u = url("https://ws.audioscrobbler.com/2.0/", ["method": "album.getinfo", "artist": c.artist, "album": c.title,
                                                                  "api_key": lastfmKey, "format": "json"]) else { completion(AlbumDetails(genre: "", year: 0, tracks: [])); return }
            json(u) { obj in
                let a = (obj as? [String: Any])?["album"] as? [String: Any] ?? [:]
                let genre = (((a["tags"] as? [String: Any])?["tag"] as? [[String: Any]])?.first?["name"] as? String)?.capitalized ?? ""
                var list = (a["tracks"] as? [String: Any])?["track"] as? [[String: Any]] ?? []
                if list.isEmpty, let one = (a["tracks"] as? [String: Any])?["track"] as? [String: Any] { list = [one] }
                let tracks = list.enumerated().map { (i, t) in
                    (disc: 1, number: ((t["@attr"] as? [String: Any])?["rank"] as? Int) ?? i + 1, title: t["name"] as? String ?? "")
                }
                completion(AlbumDetails(genre: genre, year: 0, tracks: tracks))
            }
        }
    }

    /// Aplica un resultado a un álbum de la biblioteca: datos del álbum, carátula y números de pista que falten.
    /// Solo la carátula del resultado, sin tocar los datos.
    static func applyCover(_ c: AlbumCandidate, to tracks: [Track], completion: @escaping (Bool) -> Void) {
        let urls = [c.coverURL, c.thumbURL].compactMap { $0 }
        guard !urls.isEmpty else { completion(false); return }
        firstImage(urls) { img in
            guard let img = img else { completion(false); return }
            MetadataStore.shared.setCover(img, for: tracks)
            LibraryStore.shared.regroup()
            completion(true)
        }
    }

    /// Descarga la primera carátula que exista de la lista (salta las que no tengan imagen).
    static func firstImage(_ urls: [URL], completion: @escaping (UIImage?) -> Void) {
        guard let u = urls.first else { completion(nil); return }
        image(u) { img in
            if let img = img, img.size.width >= 100 { completion(img) } else { firstImage(Array(urls.dropFirst()), completion: completion) }
        }
    }

    static func apply(_ c: AlbumCandidate, to tracks: [Track], coverFallbacks: [AlbumCandidate] = [], completion: @escaping (Bool) -> Void) {
        details(c) { det in
            MetadataStore.shared.update(tracks) { o, t in
                o.album = c.title
                o.albumArtist = c.artist
                if t.artist == "Artista desconocido" { o.artist = c.artist }
                if det.year > 0 || c.year > 0 { o.year = det.year > 0 ? det.year : c.year }
                let g = det.genre.isEmpty ? c.genre : det.genre
                if !g.isEmpty { o.genre = g }
                if t.trackNumber == 0, let m = det.tracks.max(by: { Similarity.text(t.title, $0.title) < Similarity.text(t.title, $1.title) }),
                   Similarity.text(t.title, m.title) > 0.6 {
                    o.trackNumber = m.number
                }
            }
            let urls = ([c] + coverFallbacks).compactMap { $0.coverURL }
            guard !urls.isEmpty else { LibraryStore.shared.regroup(); completion(true); return }
            firstImage(urls) { img in
                if let img = img { MetadataStore.shared.setCover(img, for: tracks) }
                LibraryStore.shared.regroup()
                completion(true)
            }
        }
    }
}

/// Parecido entre textos (0…1), sin acentos, mayúsculas ni lo que va entre paréntesis.
enum Similarity {
    static func normalize(_ s: String) -> String {
        var t = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        for (open, close) in [("(", ")"), ("[", "]")] {
            while let a = t.range(of: open), let b = t.range(of: close, range: a.upperBound..<t.endIndex) {
                t.removeSubrange(a.lowerBound..<b.upperBound)
            }
        }
        t = t.replacingOccurrences(of: "&", with: " and ")
        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        t = String(t.unicodeScalars.map { allowed.contains($0) ? Character($0) : " " })
        return t.split(separator: " ").joined(separator: " ")
    }

    static func text(_ a: String, _ b: String) -> Double {
        let x = normalize(a), y = normalize(b)
        if x.isEmpty || y.isEmpty { return 0 }
        if x == y { return 1 }
        if x.contains(y) || y.contains(x) { return 0.85 }
        let sa = Set(x.split(separator: " ")), sb = Set(y.split(separator: " "))
        let inter = Double(sa.intersection(sb).count), uni = Double(sa.union(sb).count)
        return uni > 0 ? inter / uni : 0
    }

    static func score(album: String, artist: String, candidate c: AlbumCandidate) -> Double {
        let unknownArtist = artist.isEmpty || artist == "Artista desconocido"
        let a = text(album, c.title)
        return unknownArtist ? a * 0.8 : a * 0.6 + text(artist, c.artist) * 0.4
    }
}
