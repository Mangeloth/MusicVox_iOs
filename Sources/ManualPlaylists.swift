import UIKit

// MARK: - Listas normales (hechas a mano)

struct ManualPlaylist: Codable {
    var id = UUID().uuidString
    var name: String
    var trackIds: [String] = []
    var hasCover = false
    var created = Date()

    var tracks: [Track] {
        let lib = LibraryStore.shared
        var map: [String: Track] = [:]
        for t in lib.tracks { map[t.id] = t }
        return trackIds.compactMap { map[$0] }
    }
}

extension PlaylistStore {
    private static var manualURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("manual.json")
    }
    static var coversDir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func loadManual() -> [ManualPlaylist] {
        guard let d = try? Data(contentsOf: manualURL),
              let l = try? JSONDecoder().decode([ManualPlaylist].self, from: d) else { return [] }
        return l
    }

    func saveManual() {
        if let d = try? JSONEncoder().encode(manual) { try? d.write(to: PlaylistStore.manualURL, options: .atomic) }
        NotificationCenter.default.post(name: PlaylistStore.changed, object: nil)
    }

    func manual(_ id: String) -> ManualPlaylist? { manual.first { $0.id == id } }

    @discardableResult
    func createManual(name: String, tracks: [Track] = []) -> ManualPlaylist {
        var p = ManualPlaylist(name: name.isEmpty ? "Lista nueva" : name)
        p.trackIds = tracks.map { $0.id }
        manual.insert(p, at: 0)
        saveManual()
        return p
    }

    func updateManual(_ id: String, _ change: (inout ManualPlaylist) -> Void) {
        guard let i = manual.firstIndex(where: { $0.id == id }) else { return }
        change(&manual[i])
        saveManual()
    }

    /// Agrega sin repetir canciones que ya están en la lista. Devuelve cuántas entraron.
    @discardableResult
    func add(_ tracks: [Track], to id: String) -> Int {
        var added = 0
        updateManual(id) { p in
            let have = Set(p.trackIds)
            for t in tracks where !have.contains(t.id) && !p.trackIds.contains(t.id) { p.trackIds.append(t.id); added += 1 }
        }
        return added
    }

    func deleteManual(_ id: String) {
        manual.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: PlaylistStore.coverURL(id))
        PlaylistCover.forget(id)
        saveManual()
    }

    static func coverURL(_ id: String) -> URL { coversDir.appendingPathComponent("\(id).jpg") }

    func setCover(_ image: UIImage?, for id: String) {
        let url = PlaylistStore.coverURL(id)
        if let img = image {
            let side = min(800, max(img.size.width, img.size.height))
            let s = CGSize(width: side, height: side)
            let square = UIGraphicsImageRenderer(size: s).image { _ in
                // Recorte cuadrado al centro, sin deformar.
                let k = max(side / img.size.width, side / img.size.height)
                let w = img.size.width * k, h = img.size.height * k
                img.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
            }
            try? square.jpegData(compressionQuality: 0.85)?.write(to: url, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
        PlaylistCover.forget(id)
        updateManual(id) { $0.hasCover = image != nil }
    }
}

/// Portada de una lista: la foto elegida o un mosaico con las carátulas de sus primeros álbumes.
enum PlaylistCover {
    private static let cache = NSCache<NSString, UIImage>()

    static func forget(_ id: String) {
        // Las llaves llevan el tamaño; se borra todo para no dejar versiones viejas.
        cache.removeAllObjects()
    }

    static func load(_ p: ManualPlaylist, size: CGFloat, completion: @escaping (UIImage) -> Void) {
        let key = "\(p.id)#\(Int(size))#\(p.trackIds.prefix(12).joined())#\(p.hasCover)" as NSString
        if let img = cache.object(forKey: key) { completion(img); return }
        if p.hasCover, let img = UIImage(contentsOfFile: PlaylistStore.coverURL(p.id).path) {
            cache.setObject(img, forKey: key); completion(img); return
        }
        mosaic(key: key, name: p.name, tracks: p.tracks, size: size, completion: completion)
    }

    /// Lista inteligente: mosaico con los álbumes que más suenan entre sus canciones (orden fijo,
    /// aunque la lista se reproduzca al azar, para que la portada no cambie cada vez).
    static func load(_ p: SmartPlaylist, size: CGFloat, completion: @escaping (UIImage) -> Void) {
        let picks = p.coverTracks(from: LibraryStore.shared.tracks)
        let key = "s:\(p.id)#\(Int(size))#\(picks.prefix(40).map { $0.id }.joined())" as NSString
        if let img = cache.object(forKey: key) { completion(img); return }
        mosaic(key: key, name: p.name, tracks: picks, size: size, completion: completion)
    }

    private static func mosaic(key: NSString, name: String, tracks: [Track], size: CGFloat, completion: @escaping (UIImage) -> Void) {
        // Un track por álbum, hasta 4.
        var seen = Set<String>(), picks: [Track] = []
        for t in tracks where picks.count < 4 {
            let k = t.album.lowercased() + "|" + t.artist.lowercased()
            if !seen.contains(k) { seen.insert(k); picks.append(t) }
        }
        guard !picks.isEmpty else { completion(MixArt.image(name, size: size)); return }
        let tile = picks.count >= 4 ? size / 2 : size
        var images = [UIImage?](repeating: nil, count: picks.count)
        let group = DispatchGroup()
        for (i, t) in picks.enumerated() {
            group.enter()
            ArtworkCache.shared.image(for: t, size: tile) { img in images[i] = img; group.leave() }
        }
        group.notify(queue: .main) {
            let s = CGSize(width: size, height: size)
            let out = UIGraphicsImageRenderer(size: s).image { _ in
                if picks.count >= 4 {
                    for i in 0..<4 {
                        let r = CGRect(x: CGFloat(i % 2) * tile, y: CGFloat(i / 2) * tile, width: tile, height: tile)
                        (images[i] ?? ArtworkCache.placeholder(picks[i].album, size: tile)).draw(in: r)
                    }
                } else {
                    (images[0] ?? ArtworkCache.placeholder(picks[0].album, size: size)).draw(in: CGRect(origin: .zero, size: s))
                }
            }
            cache.setObject(out, forKey: key)
            completion(out)
        }
    }
}

// MARK: - Agregar a una lista (desde cualquier menú)

enum PlaylistPicker {
    static func present(_ tracks: [Track], from vc: UIViewController, anchor: UIView?) {
        guard !tracks.isEmpty else { return }
        let title = tracks.count == 1 ? "Agregar «\(tracks[0].title)» a…" : "Agregar \(tracks.count) canciones a…"
        let a = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "+ Lista nueva…", style: .default) { _ in
            askName(on: vc, title: "Lista nueva", current: "") { name in
                let p = PlaylistStore.shared.createManual(name: name, tracks: tracks)
                vc.toast("Agregada a «\(p.name)»")
            }
        })
        for p in PlaylistStore.shared.manual.prefix(12) {
            a.addAction(UIAlertAction(title: p.name, style: .default) { _ in
                let n = PlaylistStore.shared.add(tracks, to: p.id)
                vc.toast(n == 0 ? "Ya estaba en «\(p.name)»" : "Agregada a «\(p.name)»")
            })
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        let src = anchor ?? vc.view
        a.popoverPresentationController?.sourceView = src
        a.popoverPresentationController?.sourceRect = anchor?.bounds ?? CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 1, height: 1)
        vc.present(a, animated: true)
    }

    static func askName(on vc: UIViewController, title: String, current: String, done: @escaping (String) -> Void) {
        let al = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        al.addTextField { f in
            f.text = current
            f.placeholder = "Nombre de la lista"
            f.autocapitalizationType = .sentences
            f.clearButtonMode = .whileEditing
        }
        al.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        al.addAction(UIAlertAction(title: "Guardar", style: .default) { [weak al] _ in
            let name = (al?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            done(name.isEmpty ? "Lista nueva" : name)
        })
        vc.present(al, animated: true)
    }
}

// MARK: - Pantalla de una lista normal

final class ManualPlaylistViewController: ListScreen, UITableViewDataSource, UITableViewDelegate,
    UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let id: String
    private var tracks: [Track] = []
    private lazy var table = styledTable()
    private let cover = UIImageView()
    private let pencil = UILabel()
    private let nameLabel = UILabel()
    private let infoLabel = UILabel()
    private let playButton = PillButton(title: "Reproducir", height: 40)
    private let shuffleButton = PillButton(title: "Aleatorio", height: 40)
    private let addButton = PillButton(title: "+ Agregar", height: 36)
    private let editButton = PillButton(title: "Editar", height: 36)
    private let emptyLabel = UILabel()
    private var reordering = false

    init(id: String) {
        self.id = id
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    private var playlist: ManualPlaylist? { PlaylistStore.shared.manual(id) }

    override func viewDidLoad() {
        super.viewDidLoad()
        table.dataSource = self
        table.delegate = self
        table.allowsSelectionDuringEditing = false
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        cover.contentMode = .scaleAspectFill
        cover.layer.cornerRadius = 14
        cover.clipsToBounds = true
        cover.isUserInteractionEnabled = true
        cover.translatesAutoresizingMaskIntoConstraints = false
        cover.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(coverTapped)))
        pencil.text = "✎"
        pencil.font = Fonts.body(16, .bold)
        pencil.textAlignment = .center
        pencil.backgroundColor = Theme.accent
        pencil.textColor = UIColor(hex: 0x0B0B0D)
        pencil.layer.cornerRadius = 17
        pencil.clipsToBounds = true
        pencil.translatesAutoresizingMaskIntoConstraints = false
        let coverBox = UIView()
        coverBox.translatesAutoresizingMaskIntoConstraints = false
        coverBox.addSubview(cover)
        coverBox.addSubview(pencil)

        nameLabel.font = Fonts.body(22, .bold); nameLabel.numberOfLines = 2; nameLabel.textAlignment = .center
        nameLabel.isUserInteractionEnabled = true
        nameLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(rename)))
        infoLabel.font = Fonts.body(12); infoLabel.textAlignment = .center
        playButton.isOn = true
        playButton.addAction { [weak self] in
            guard let s = self, !s.tracks.isEmpty else { return }
            PlayerEngine.shared.play(s.tracks)
        }
        shuffleButton.addAction { [weak self] in
            guard let s = self, !s.tracks.isEmpty else { return }
            PlayerEngine.shared.play(s.tracks, startAt: Int.random(in: 0..<s.tracks.count), shuffled: true)
        }
        addButton.addAction { [weak self] in self?.openPicker() }
        editButton.addAction { [weak self] in self?.showEditMenu() }
        let row1 = UIStackView(arrangedSubviews: [playButton, shuffleButton])
        row1.spacing = 12; row1.distribution = .fillEqually
        let row2 = UIStackView(arrangedSubviews: [addButton, editButton])
        row2.spacing = 12; row2.distribution = .fillEqually
        emptyLabel.text = "Lista vacía. Toca «+ Agregar» para elegir canciones, o desliza una canción en tu biblioteca y elige «Lista»."
        emptyLabel.font = Fonts.body(13); emptyLabel.numberOfLines = 0; emptyLabel.textAlignment = .center

        let header = UIStackView(arrangedSubviews: [coverBox, nameLabel, infoLabel, row1, row2, emptyLabel])
        header.axis = .vertical; header.spacing = 6; header.alignment = .center
        header.setCustomSpacing(16, after: coverBox)
        header.setCustomSpacing(14, after: infoLabel)
        header.setCustomSpacing(10, after: row1)
        header.setCustomSpacing(12, after: row2)
        header.translatesAutoresizingMaskIntoConstraints = false
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 440))
        container.addSubview(header)
        NSLayoutConstraint.activate([
            coverBox.widthAnchor.constraint(equalToConstant: 220), coverBox.heightAnchor.constraint(equalToConstant: 220),
            cover.leadingAnchor.constraint(equalTo: coverBox.leadingAnchor), cover.trailingAnchor.constraint(equalTo: coverBox.trailingAnchor),
            cover.topAnchor.constraint(equalTo: coverBox.topAnchor), cover.bottomAnchor.constraint(equalTo: coverBox.bottomAnchor),
            pencil.widthAnchor.constraint(equalToConstant: 34), pencil.heightAnchor.constraint(equalToConstant: 34),
            pencil.trailingAnchor.constraint(equalTo: coverBox.trailingAnchor, constant: 8),
            pencil.bottomAnchor.constraint(equalTo: coverBox.bottomAnchor, constant: 8),
            row1.widthAnchor.constraint(equalToConstant: 280),
            row2.widthAnchor.constraint(equalToConstant: 280),
            emptyLabel.widthAnchor.constraint(equalToConstant: 280),
            nameLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 320),
            header.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            header.centerXAnchor.constraint(equalTo: container.centerXAnchor)
        ])
        table.tableHeaderView = container

        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PlaylistStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: LibraryStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: PlayerEngine.changed, object: nil)
        reload()
        applyListTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let h = table.tableHeaderView {
            let height: CGFloat = emptyLabel.isHidden ? 440 : 500
            if h.frame.width != table.bounds.width || h.frame.height != height {
                h.frame = CGRect(x: 0, y: 0, width: table.bounds.width, height: height)
                table.tableHeaderView = h
            }
        }
    }

    @objc private func reload() {
        guard let p = playlist else { navigationController?.popViewController(animated: true); return }
        tracks = p.tracks
        title = nil
        nameLabel.text = p.name
        let total = tracks.reduce(0) { $0 + $1.duration }
        let h = Int(total) / 3600, m = (Int(total) % 3600) / 60
        infoLabel.text = "\(tracks.count) \(tracks.count == 1 ? "canción" : "canciones") · " + (h > 0 ? "\(h) h \(m) min" : "\(m) min")
        emptyLabel.isHidden = !tracks.isEmpty
        PlaylistCover.load(p, size: 440) { [weak self] img in self?.cover.image = img }
        if !reordering { table.reloadData() }
        view.setNeedsLayout()
    }

    @objc private func playerChanged() { if !reordering { table.reloadData() } }

    override func applyListTheme() {
        let theme = Theme.current
        nameLabel.textColor = theme.fg
        infoLabel.textColor = theme.fg2
        emptyLabel.textColor = theme.fg3
        table.reloadData()
    }

    // MARK: Edición

    @objc private func coverTapped() { showCoverMenu(anchor: cover) }

    private func showCoverMenu(anchor: UIView) {
        let a = UIAlertController(title: "Portada de la lista", message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Elegir foto…", style: .default) { [weak self] _ in self?.pickPhoto() })
        if playlist?.hasCover == true {
            a.addAction(UIAlertAction(title: "Usar mosaico de carátulas", style: .default) { [weak self] _ in
                guard let s = self else { return }
                PlaylistStore.shared.setCover(nil, for: s.id)
            })
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = anchor
        a.popoverPresentationController?.sourceRect = anchor.bounds
        present(a, animated: true)
    }

    private func showEditMenu() {
        let a = UIAlertController(title: playlist?.name, message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Cambiar nombre", style: .default) { [weak self] _ in self?.rename() })
        a.addAction(UIAlertAction(title: "Cambiar portada", style: .default) { [weak self] _ in
            guard let s = self else { return }
            s.showCoverMenu(anchor: s.cover)
        })
        if tracks.count > 1 {
            a.addAction(UIAlertAction(title: "Ordenar y quitar canciones", style: .default) { [weak self] _ in self?.setReordering(true) })
        }
        a.addAction(UIAlertAction(title: "Borrar lista", style: .destructive) { [weak self] _ in self?.confirmDelete() })
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = editButton
        a.popoverPresentationController?.sourceRect = editButton.bounds
        present(a, animated: true)
    }

    @objc private func rename() {
        PlaylistPicker.askName(on: self, title: "Nombre de la lista", current: playlist?.name ?? "") { [weak self] name in
            guard let s = self else { return }
            PlaylistStore.shared.updateManual(s.id) { $0.name = name }
        }
    }

    private func confirmDelete() {
        let al = UIAlertController(title: "Borrar «\(playlist?.name ?? "")»", message: "Las canciones siguen en tu biblioteca; solo se borra la lista.", preferredStyle: .alert)
        al.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        al.addAction(UIAlertAction(title: "Borrar", style: .destructive) { [weak self] _ in
            guard let s = self else { return }
            PlaylistStore.shared.deleteManual(s.id)
        })
        present(al, animated: true)
    }

    private func setReordering(_ on: Bool) {
        reordering = on
        table.setEditing(on, animated: true)
        navigationItem.rightBarButtonItem = on ? UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(doneReordering)) : nil
        if !on { reload() }
    }

    @objc private func doneReordering() { setReordering(false) }

    private func pickPhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else { return }
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true          // recorte cuadrado
        picker.delegate = self
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let img = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage)
        picker.dismiss(animated: true)
        if let img = img { PlaylistStore.shared.setCover(img, for: id) }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }

    private func openPicker() {
        let picker = TrackPickerViewController(excluding: Set(playlist?.trackIds ?? [])) { [weak self] chosen in
            guard let s = self else { return }
            let n = PlaylistStore.shared.add(chosen, to: s.id)
            if n > 0 { s.toast(n == 1 ? "1 canción agregada" : "\(n) canciones agregadas") }
        }
        let nav = GlassNavigationController(rootViewController: picker)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    // MARK: Tabla

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { tracks.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        let t = tracks[indexPath.row], theme = Theme.current
        cell.number.isHidden = true
        cell.art.isHidden = false
        cell.art.load(t, size: 44, fallback: t.album)
        cell.title.text = t.title
        cell.subtitle.text = "\(t.artist) — \(t.album)"
        cell.time.text = formatTime(t.duration)
        let playing = PlayerEngine.shared.current?.id == t.id
        cell.title.textColor = playing ? theme.accentText : theme.fg
        cell.subtitle.textColor = theme.fg2
        cell.time.textColor = theme.fg3
        cell.showsReorderControl = true
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        PlayerEngine.shared.play(tracks, startAt: indexPath.row)
    }

    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool { true }

    func tableView(_ tableView: UITableView, moveRowAt from: IndexPath, to: IndexPath) {
        let t = tracks.remove(at: from.row)
        tracks.insert(t, at: to.row)
        let ids = tracks.map { $0.id }
        PlaylistStore.shared.updateManual(id) { p in
            // Se conservan los ids de canciones que hoy no están en la biblioteca (p. ej. nube sin sincronizar).
            let missing = p.trackIds.filter { !ids.contains($0) }
            p.trackIds = ids + missing
        }
    }

    func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        reordering ? .delete : .none
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        removeTrack(at: indexPath)
    }

    private func removeTrack(at indexPath: IndexPath) {
        let t = tracks.remove(at: indexPath.row)
        table.deleteRows(at: [indexPath], with: .automatic)
        PlaylistStore.shared.updateManual(id) { p in
            if let i = p.trackIds.firstIndex(of: t.id) { p.trackIds.remove(at: i) }
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !reordering else { return nil }
        let remove = UIContextualAction(style: .destructive, title: "Quitar") { [weak self] _, _, done in
            self?.removeTrack(at: indexPath); done(true)
        }
        let base = queueActions([tracks[indexPath.row]])
        return UISwipeActionsConfiguration(actions: [remove] + base.actions)
    }
}

// MARK: - Elegir canciones para una lista

final class TrackPickerViewController: ListScreen, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    private let excluding: Set<String>
    private let onDone: ([Track]) -> Void
    private lazy var table = styledTable()
    private let search = UISearchBar()
    private var all: [Track] = []
    private var shown: [Track] = []
    private var chosen: [String] = []      // en el orden en que se tocaron

    init(excluding: Set<String>, onDone: @escaping ([Track]) -> Void) {
        self.excluding = excluding
        self.onDone = onDone
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Agregar canciones"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Cancelar", style: .plain, target: self, action: #selector(cancel))
        search.searchBarStyle = .minimal
        search.placeholder = "Buscar canción, artista o álbum"
        search.delegate = self
        search.autocapitalizationType = .none
        search.translatesAutoresizingMaskIntoConstraints = false
        table.dataSource = self
        table.delegate = self
        table.keyboardDismissMode = .onDrag
        view.addSubview(search)
        view.addSubview(table)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: g.topAnchor, constant: 4),
            search.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            search.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            table.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 4),
            table.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        all = LibraryStore.shared.tracks.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        filter()
        updateDone()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func filter() {
        let q = Similarity.normalize((search.text ?? "").trimmingCharacters(in: .whitespaces))
        shown = q.isEmpty ? all : all.filter { Similarity.normalize("\($0.title) \($0.artist) \($0.album)").contains(q) }
        table.reloadData()
    }

    private func updateDone() {
        let b = UIBarButtonItem(title: chosen.isEmpty ? "Agregar" : "Agregar (\(chosen.count))", style: .done, target: self, action: #selector(done))
        b.isEnabled = !chosen.isEmpty
        b.tintColor = Theme.current.accentText
        navigationItem.rightBarButtonItem = b
    }

    @objc private func cancel() { dismiss(animated: true) }

    @objc private func done() {
        var map: [String: Track] = [:]
        for t in all { map[t.id] = t }
        let picked = chosen.compactMap { map[$0] }
        dismiss(animated: true) { self.onDone(picked) }
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) { filter() }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) { searchBar.resignFirstResponder() }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { shown.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        let t = shown[indexPath.row], theme = Theme.current
        let inList = excluding.contains(t.id)
        let on = chosen.contains(t.id)
        cell.number.isHidden = true
        cell.art.isHidden = false
        cell.art.load(t, size: 44, fallback: t.album)
        cell.title.text = t.title
        cell.subtitle.text = inList ? "Ya está en la lista" : "\(t.artist) — \(t.album)"
        cell.time.text = on ? "✓" : nil
        cell.time.font = Fonts.body(20, .bold)
        cell.time.textColor = theme.accentText
        cell.title.textColor = on ? theme.accentText : (inList ? theme.fg3 : theme.fg)
        cell.subtitle.textColor = theme.fg2
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        let t = shown[indexPath.row]
        guard !excluding.contains(t.id) else { return }
        if let i = chosen.firstIndex(of: t.id) { chosen.remove(at: i) } else { chosen.append(t.id) }
        UISelectionFeedbackGenerator().selectionChanged()
        tableView.reloadRows(at: [indexPath], with: .none)
        updateDone()
    }
}
