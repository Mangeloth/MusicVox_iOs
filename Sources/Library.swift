import UIKit
import MediaPlayer
import AVFoundation

/// Una canción de la biblioteca unificada: sincronizada desde iTunes/Finder o archivo propio de la app.
final class Track {
    enum Source { case synced(MPMediaItem), file(URL), cloud(CloudFile) }

    let id: String
    let source: Source
    var title: String
    var artist: String
    var album: String
    var albumArtist: String
    var genre: String
    var year: Int
    let duration: TimeInterval
    var trackNumber: Int
    let discNumber: Int
    let dateAdded: Date
    /// true si MusicVox le aplicó datos propios (capa solo de la app).
    var hasOverride = false
    private var fileArtwork: UIImage?
    private var fileArtworkLoaded = false

    init(item: MPMediaItem) {
        id = "s:\(item.persistentID)"
        source = .synced(item)
        title = item.title?.nonEmpty ?? "Sin título"
        artist = item.artist?.nonEmpty ?? "Artista desconocido"
        album = item.albumTitle?.nonEmpty ?? "Álbum desconocido"
        albumArtist = item.albumArtist?.nonEmpty ?? artist
        duration = item.playbackDuration
        trackNumber = item.albumTrackNumber
        discNumber = item.discNumber
        dateAdded = item.dateAdded
        genre = item.genre?.nonEmpty ?? ""
        if let n = item.value(forProperty: "year") as? NSNumber, n.intValue > 0 { year = n.intValue }
        else if let d = item.releaseDate { year = Calendar.current.component(.year, from: d) }
        else { year = 0 }
    }

    init(cloud f: CloudFile) {
        id = f.trackId
        source = .cloud(f)
        title = f.title?.nonEmpty ?? (f.name as NSString).deletingPathExtension
        artist = f.artist?.nonEmpty ?? "Artista desconocido"
        album = f.album?.nonEmpty ?? "Álbum desconocido"
        albumArtist = f.albumArtist?.nonEmpty ?? artist
        genre = f.genre ?? ""
        year = f.year ?? 0
        duration = f.duration ?? 0
        trackNumber = f.track ?? 0
        discNumber = 1
        dateAdded = f.modified ?? Date.distantPast
    }

    init(url: URL, root: URL) {
        id = "f:" + url.path.replacingOccurrences(of: root.path, with: "")
        source = .file(url)
        let asset = AVURLAsset(url: url)
        var meta: [String: String] = [:]
        var number = 0
        for m in asset.commonMetadata {
            guard let key = m.commonKey?.rawValue else { continue }
            if let v = m.stringValue { meta[key] = v }
        }
        for format in asset.availableMetadataFormats {
            for m in asset.metadata(forFormat: format) {
                let k = (m.identifier?.rawValue ?? "").lowercased()
                if (k.contains("trackno") || k.contains("tracknumber") || k.hasSuffix("trkn") || k.hasSuffix("trck")), number == 0 {
                    if let n = m.numberValue?.intValue { number = n }
                    else if let s = m.stringValue, let n = Int(s.split(separator: "/").first ?? "") { number = n }
                    else if let d = m.dataValue, d.count >= 4 { number = Int(d[3]) }
                }
                if (k.hasSuffix("tcon") || k.hasSuffix("gen") || k.contains("genre")), meta["genre"] == nil, let v = m.stringValue {
                    meta["genre"] = v
                }
                if (k.hasSuffix("tdrc") || k.hasSuffix("tyer") || k.hasSuffix("day") || k.hasSuffix("year")), meta["year"] == nil, let v = m.stringValue {
                    meta["year"] = v
                }
                if (k.hasSuffix("tpe2") || k.hasSuffix("aart") || k.contains("albumartist")), meta["albumArtist"] == nil, let v = m.stringValue {
                    meta["albumArtist"] = v
                }
            }
        }
        let fallbackTitle = url.deletingPathExtension().lastPathComponent
        title = meta["title"]?.nonEmpty ?? fallbackTitle
        artist = meta["artist"]?.nonEmpty ?? "Artista desconocido"
        album = meta["albumName"]?.nonEmpty ?? url.deletingLastPathComponent().lastPathComponent
        albumArtist = meta["albumArtist"]?.nonEmpty ?? artist
        duration = asset.duration.seconds.isFinite ? asset.duration.seconds : 0
        trackNumber = number
        discNumber = 1
        genre = meta["genre"]?.nonEmpty ?? ""
        let yearText = meta["year"] ?? meta["creationDate"] ?? ""
        year = Int(String(yearText.prefix(4))) ?? 0
        dateAdded = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
    }

    /// Dirección para AVPlayer. Es nil en canciones con DRM o en la nube: esas las toca el reproductor del sistema.
    var playableURL: URL? {
        switch source {
        case .file(let url): return url
        case .synced(let item): return item.hasProtectedAsset ? nil : item.assetURL
        case .cloud(let f): return CloudStore.shared.localURL(f)
        }
    }

    var isSynced: Bool { if case .synced = source { return true }; return false }

    var mediaItem: MPMediaItem? { if case .synced(let i) = source { return i }; return nil }

    var folderPath: String? {
        if case .file(let url) = source { return url.deletingLastPathComponent().path }
        return nil
    }

    func artwork(size: CGFloat) -> UIImage? {
        if let custom = MetadataStore.shared.cover(for: id) { return custom }
        return originalArtwork(size: size)
    }

    func originalArtwork(size: CGFloat) -> UIImage? {
        switch source {
        case .synced(let item):
            return item.artwork?.image(at: CGSize(width: size, height: size))
        case .cloud(let f):
            if !fileArtworkLoaded {
                fileArtwork = CloudStore.shared.artwork(f)
                fileArtworkLoaded = fileArtwork != nil
            }
            return fileArtwork
        case .file(let url):
            if !fileArtworkLoaded {
                fileArtworkLoaded = true
                let asset = AVURLAsset(url: url)
                for m in asset.commonMetadata where m.commonKey == .commonKeyArtwork {
                    if let d = m.dataValue, let img = UIImage(data: d) { fileArtwork = img; break }
                }
                if fileArtwork == nil {
                    // Carátula suelta en la carpeta (cover.jpg, folder.jpg…)
                    let dir = url.deletingLastPathComponent()
                    for name in ["cover.jpg", "cover.png", "folder.jpg", "front.jpg", "Cover.jpg", "Folder.jpg"] {
                        if let img = UIImage(contentsOfFile: dir.appendingPathComponent(name).path) { fileArtwork = img; break }
                    }
                }
            }
            return fileArtwork
        }
    }
}

/// Álbum agrupado por artista del álbum + título.
final class Album {
    let key: String
    let title: String
    let artist: String
    var tracks: [Track] = []
    init(key: String, title: String, artist: String) { self.key = key; self.title = title; self.artist = artist }
    var representative: Track? { tracks.first }
    var hasSynced: Bool { tracks.contains { $0.isSynced } }
    var hasFiles: Bool { tracks.contains { !$0.isSynced } }
}

final class Artist {
    let name: String
    var tracks: [Track] = []
    var albumCount = 0
    init(name: String) { self.name = name }
}

/// Biblioteca unificada. Lee lo sincronizado (MPMediaLibrary) y los archivos de la carpeta Documentos de la app.
final class LibraryStore {
    static let shared = LibraryStore()
    static let changed = Notification.Name("MusicVoxLibraryChanged")
    static let audioExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff", "caf", "flac", "alac", "mp4", "m4b"]

    private(set) var tracks: [Track] = []
    private(set) var albums: [Album] = []
    private(set) var artists: [Artist] = []
    private(set) var isLoading = false
    private(set) var syncedAuthorized = false
    private(set) var syncedDenied = false

    private let queue = DispatchQueue(label: "musicvox.library", qos: .userInitiated)
    /// Archivos ya leídos (ruta → fecha de modificación y canción) para no releer metadatos en cada recarga.
    private var fileCache: [String: (Date, Track)] = [:]

    func invalidateFileCache() { queue.async { self.fileCache.removeAll() } }
    private var reloadPending = false

    var documentsURL: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    var syncedCount: Int { tracks.filter { $0.isSynced }.count }
    var fileCount: Int { tracks.count - syncedCount }

    private init() {
        NotificationCenter.default.addObserver(self, selector: #selector(externalChange), name: .MPMediaLibraryDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(externalChange), name: UIApplication.willEnterForegroundNotification, object: nil)
        MPMediaLibrary.default().beginGeneratingLibraryChangeNotifications()
    }

    @objc private func externalChange() { reload() }

    /// Pide permiso (si hace falta) y vuelve a leer todo.
    private var reloadCallbacks: [() -> Void] = []

    func reload(completion: (() -> Void)? = nil) {
        if let c = completion { reloadCallbacks.append(c) }
        if isLoading { reloadPending = true; return }
        isLoading = true
        post()
        let status = MPMediaLibrary.authorizationStatus()
        if status == .notDetermined {
            MPMediaLibrary.requestAuthorization { _ in DispatchQueue.main.async { self.isLoading = false; self.reload() } }
            return
        }
        syncedAuthorized = status == .authorized
        syncedDenied = status == .denied || status == .restricted
        let root = documentsURL
        let readSynced = syncedAuthorized
        queue.async {
            var list: [Track] = []
            if readSynced {
                let q = MPMediaQuery.songs()
                q.addFilterPredicate(MPMediaPropertyPredicate(value: false, forProperty: MPMediaItemPropertyIsCloudItem))
                for item in q.items ?? [] where item.mediaType.contains(.music) || item.mediaType == .anyAudio {
                    list.append(Track(item: item))
                }
            }
            list.append(contentsOf: self.scanFiles(root: root))
            list.append(contentsOf: CloudStore.shared.allFiles().map { Track(cloud: $0) })
            for t in list { MetadataStore.shared.apply(to: t) }
            let (albums, artists) = LibraryStore.group(list)
            DispatchQueue.main.async {
                self.tracks = list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                self.albums = albums
                self.artists = artists
                self.isLoading = false
                self.post()
                if self.reloadPending { self.reloadPending = false; self.reload(); return }
                let cbs = self.reloadCallbacks
                self.reloadCallbacks.removeAll()
                cbs.forEach { $0() }
            }
        }
    }

    private func post() { NotificationCenter.default.post(name: LibraryStore.changed, object: nil) }

    /// Vuelve a agrupar sin releer (después de editar metadatos).
    func regroup() {
        let (a, ar) = LibraryStore.group(tracks)
        albums = a; artists = ar
        tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        post()
    }

    func track(id: String) -> Track? { tracks.first { $0.id == id } }

    /// Canciones de una lista de iTunes, en el orden de la lista.
    func tracks(for items: [MPMediaItem]) -> [Track] {
        var map: [String: Track] = [:]
        for t in tracks where t.isSynced { map[t.id] = t }
        return items.compactMap { map["s:\($0.persistentID)"] }
    }

    /// Subcarpetas y canciones dentro de una carpeta (ruta absoluta) de Documentos.
    func folderContents(_ path: String) -> (folders: [String], tracks: [Track]) {
        var sub = Set<String>()
        var here: [Track] = []
        let prefix = path.hasSuffix("/") ? path : path + "/"
        for t in tracks {
            guard let f = t.folderPath else { continue }
            if f == path { here.append(t) }
            else if f.hasPrefix(prefix) {
                let rest = f.dropFirst(prefix.count)
                if let first = rest.split(separator: "/").first { sub.insert(prefix + first) }
            }
        }
        here.sort { ($0.trackNumber, $0.title) < ($1.trackNumber, $1.title) }
        return (sub.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }, here)
    }

    private func scanFiles(root: URL) -> [Track] {
        let fm = FileManager.default
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        // Archivo guía para que la carpeta se vea en la app Archivos.
        let hint = root.appendingPathComponent("Pon tu música aquí.txt")
        if !fm.fileExists(atPath: hint.path) {
            try? "Copia aquí tus canciones (MP3, M4A, FLAC, WAV…). Puedes usar subcarpetas por artista o álbum. MusicVox las detecta solas.".write(to: hint, atomically: true, encoding: .utf8)
        }
        guard let e = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey], options: [.skipsHiddenFiles]) else { return [] }
        var out: [Track] = []
        var seen: [String: (Date, Track)] = [:]
        for case let url as URL in e where LibraryStore.audioExtensions.contains(url.pathExtension.lowercased()) {
            let mdate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let t: Track
            if let c = fileCache[url.path], c.0 == mdate { t = c.1 } else { t = Track(url: url, root: root) }
            seen[url.path] = (mdate, t)
            out.append(t)
        }
        fileCache = seen
        return out
    }

    private static func group(_ list: [Track]) -> ([Album], [Artist]) {
        var albumMap: [String: Album] = [:]
        var artistMap: [String: Artist] = [:]
        for t in list {
            let key = t.albumArtist.lowercased() + "|" + t.album.lowercased()
            let a = albumMap[key] ?? Album(key: key, title: t.album, artist: t.albumArtist)
            a.tracks.append(t)
            albumMap[key] = a
            let ak = t.albumArtist.lowercased()
            let ar = artistMap[ak] ?? Artist(name: t.albumArtist)
            ar.tracks.append(t)
            artistMap[ak] = ar
        }
        for a in albumMap.values {
            a.tracks.sort { ($0.discNumber, $0.trackNumber, $0.title) < ($1.discNumber, $1.trackNumber, $1.title) }
        }
        for ar in artistMap.values {
            ar.albumCount = Set(ar.tracks.map { $0.album.lowercased() }).count
            ar.tracks.sort { ($0.album, $0.discNumber, $0.trackNumber) < ($1.album, $1.discNumber, $1.trackNumber) }
        }
        let albums = albumMap.values.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        let artists = artistMap.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return (albums, artists)
    }
}

extension String {
    var nonEmpty: String? {
        let s = trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }
}

/// Caché de carátulas en miniatura para que las listas no se traben.
final class ArtworkCache {
    static let shared = ArtworkCache()
    private let cache = NSCache<NSString, UIImage>()
    private let queue = DispatchQueue(label: "musicvox.artwork", qos: .userInitiated)

    init() { cache.countLimit = Settings.isLowEndDevice ? 150 : 600 }

    func clear() { cache.removeAllObjects() }

    func image(for track: Track, size: CGFloat, completion: @escaping (UIImage?) -> Void) {
        let key = "\(track.id)#\(Int(size))" as NSString
        if let img = cache.object(forKey: key) { completion(img); return }
        queue.async {
            let scale = UIScreen.main.scale
            var img = track.artwork(size: size * scale)
            if let src = img, max(src.size.width, src.size.height) > size * scale * 1.3 {
                let target = CGSize(width: size, height: size)
                img = UIGraphicsImageRenderer(size: target).image { _ in src.draw(in: CGRect(origin: .zero, size: target)) }
            }
            if let img = img { self.cache.setObject(img, forKey: key) }
            DispatchQueue.main.async { completion(img) }
        }
    }

    /// Carátula de reemplazo con los colores de la paleta y la inicial del álbum.
    static func placeholder(_ text: String, size: CGFloat) -> UIImage {
        let pal = Settings.shared.palette
        let s = CGSize(width: size, height: size)
        return UIGraphicsImageRenderer(size: s).image { ctx in
            let colors = [pal.color(0.4).cgColor, pal.color(0.85).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: size, y: size), options: [])
            }
            let letter = String(text.prefix(1)).uppercased() as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size * 0.42, weight: .bold),
                                                        .foregroundColor: UIColor(white: 1, alpha: 0.85)]
            let ls = letter.size(withAttributes: attrs)
            letter.draw(at: CGPoint(x: (size - ls.width) / 2, y: (size - ls.height) / 2), withAttributes: attrs)
        }
    }
}
