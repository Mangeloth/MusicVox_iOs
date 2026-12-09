import UIKit

// MARK: - Celdas

final class TrackCell: UITableViewCell {
    static let id = "track"
    let art = ArtworkView(radius: 6)
    let title = UILabel()
    let subtitle = UILabel()
    let time = UILabel()
    let number = UILabel()
    private var artWidth: NSLayoutConstraint!

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        title.font = Fonts.body(15, .medium)
        subtitle.font = Fonts.body(12)
        time.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        number.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        number.textAlignment = .center
        let texts = UIStackView(arrangedSubviews: [title, subtitle])
        texts.axis = .vertical; texts.spacing = 2
        let row = UIStackView(arrangedSubviews: [number, art, texts, time])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        time.setContentHuggingPriority(.required, for: .horizontal)
        time.setContentCompressionResistancePriority(.required, for: .horizontal)
        artWidth = art.widthAnchor.constraint(equalToConstant: 44)
        NSLayoutConstraint.activate([
            artWidth, art.heightAnchor.constraint(equalTo: art.widthAnchor),
            number.widthAnchor.constraint(equalToConstant: 26),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 7),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -7)
        ])
        let sel = UIView()
        sel.backgroundColor = UIColor(white: 0.5, alpha: 0.18)
        selectedBackgroundView = sel
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    /// `showNumber`: en la vista de álbum se ve el número de pista en lugar de la carátula.
    func configure(_ t: Track, showNumber: Bool, playing: Bool) {
        let theme = Theme.current
        title.text = t.title
        subtitle.text = showNumber ? t.artist : "\(t.artist) · \(t.album)"
        let dur = t.duration > 0 ? formatTime(t.duration) : "–"
        time.text = t.isCloud ? (t.isRemote ? "☁\u{FE0E} " : (CloudStore.shared.isPinned(t.id) ? "⬇\u{FE0E} " : "")) + dur : dur
        number.isHidden = !showNumber
        art.isHidden = showNumber
        number.text = t.trackNumber > 0 ? "\(t.trackNumber)" : "–"
        if !showNumber { art.load(t, size: 44, fallback: t.album) }
        title.textColor = playing ? theme.accentText : theme.fg
        subtitle.textColor = theme.fg2
        time.textColor = theme.fg3
        number.textColor = playing ? theme.accentText : theme.fg3
    }
}

final class AlbumCell: UICollectionViewCell {
    static let id = "album"
    let art = ArtworkView(radius: 10)
    let title = UILabel()
    let subtitle = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        title.font = Fonts.body(14, .semibold)
        subtitle.font = Fonts.body(12)
        let s = UIStackView(arrangedSubviews: [art, title, subtitle])
        s.axis = .vertical; s.spacing = 3
        s.setCustomSpacing(8, after: art)
        s.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(s)
        NSLayoutConstraint.activate([
            art.heightAnchor.constraint(equalTo: art.widthAnchor),
            s.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            s.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            s.topAnchor.constraint(equalTo: contentView.topAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func configure(_ a: Album, side: CGFloat, showYear: Bool = false) {
        let theme = Theme.current
        title.text = a.title
        if showYear {
            let y = a.tracks.map { $0.year }.first { $0 > 0 }
            subtitle.text = y.map { "\($0)" } ?? "\(a.tracks.count) \(a.tracks.count == 1 ? "canción" : "canciones")"
        } else {
            subtitle.text = a.artist
        }
        title.textColor = theme.fg
        subtitle.textColor = theme.fg2
        art.load(a.representative, size: side, fallback: a.title)
    }
}

// MARK: - Base para pantallas con lista

class ListScreen: UIViewController {
    let background = STGBackgroundView()
    override var preferredStatusBarStyle: UIStatusBarStyle { Theme.current.statusBar }

    override func viewDidLoad() {
        super.viewDidLoad()
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor), background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.topAnchor.constraint(equalTo: view.topAnchor), background.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(themeDidChange), name: Settings.changed, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc func themeDidChange() {
        setNeedsStatusBarAppearanceUpdate()
        applyListTheme()
    }

    func applyListTheme() {}

    /// Deslizar a la izquierda: tocar a continuación o agregar a la cola.
    func queueActions(_ tracks: [Track]) -> UISwipeActionsConfiguration {
        let next = UIContextualAction(style: .normal, title: "Siguiente") { [weak self] _, _, done in
            PlayerEngine.shared.playNext(tracks); self?.toast("Suena a continuación"); done(true)
        }
        next.backgroundColor = Theme.accent
        let later = UIContextualAction(style: .normal, title: "A la cola") { [weak self] _, _, done in
            PlayerEngine.shared.enqueue(tracks); self?.toast("Agregada a la cola"); done(true)
        }
        later.backgroundColor = UIColor(hex: 0x6B5BFF)
        let list = UIContextualAction(style: .normal, title: "Lista") { [weak self] _, _, done in
            if let s = self { PlaylistPicker.present(tracks, from: s, anchor: nil) }
            done(true)
        }
        list.backgroundColor = UIColor(hex: 0x2E2E36)
        let c = UISwipeActionsConfiguration(actions: [next, later, list])
        c.performsFirstActionWithFullSwipe = true
        return c
    }

    func styledTable() -> UITableView {
        let t = UITableView(frame: .zero, style: .plain)
        t.backgroundColor = .clear
        t.separatorStyle = .none
        t.rowHeight = 58
        t.translatesAutoresizingMaskIntoConstraints = false
        t.register(TrackCell.self, forCellReuseIdentifier: TrackCell.id)
        t.indicatorStyle = Theme.current.dark ? .white : .black
        return t
    }
}

// MARK: - Biblioteca

final class LibraryViewController: ListScreen, UITableViewDataSource, UITableViewDelegate,
    UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchBarDelegate {

    private enum Mode: Int { case songs, albums, artists, folders }
    private var mode: Mode = .albums
    private let titleLabel = UILabel()
    private let countLabel = UILabel()
    private let segments = UISegmentedControl(items: ["Canciones", "Álbumes", "Artistas", "Carpetas"])
    private let search = UISearchBar()
    private lazy var table = styledTable()
    private let layout = UICollectionViewFlowLayout()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let emptyCard = GlassView()
    private let emptyTitle = UILabel()
    private let emptyBody = UILabel()
    private let spinner = UIActivityIndicatorView(style: .white)

    private var songs: [Track] = []
    private var albums: [Album] = []
    private var artists: [Artist] = []
    private var folders: [String] = []
    private var folderTracks: [Track] = []
    private let flowButton = UIButton(type: .system)
    private let importButton = UIButton(type: .system)
    private let playAllButton = PillButton(title: "Reproducir todo", height: 36)
    private let shuffleAllButton = PillButton(title: " Aleatorio", height: 36)
    private lazy var songActions = UIStackView(arrangedSubviews: [playAllButton, shuffleAllButton])

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Biblioteca"
        importButton.setTitle("Importar", for: .normal)
        importButton.titleLabel?.font = Fonts.body(15, .semibold)
        importButton.addAction { [weak self] in if let s = self { MusicImporter.shared.present(from: s) } }
        flowButton.setTitle("Carrusel", for: .normal)
        flowButton.titleLabel?.font = Fonts.body(15, .semibold)
        flowButton.addAction { [weak self] in self?.openCarousel() }
        if let m = startMode, let mm = Mode(rawValue: m) { mode = mm }
        if traitCollection.userInterfaceIdiom == .pad {
            grid.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:))))
        }
        titleLabel.font = Fonts.title(32)
        countLabel.font = Fonts.body(13)
        segments.selectedSegmentIndex = mode.rawValue
        segments.addAction(for: .valueChanged) { [weak self] in
            guard let self = self else { return }
            self.mode = Mode(rawValue: self.segments.selectedSegmentIndex) ?? .songs
            self.reloadData()
        }
        shuffleAllButton.isOn = true
        shuffleAllButton.setImage(Icons.shuffle.withRenderingMode(.alwaysTemplate), for: .normal)
        shuffleAllButton.tintColor = UIColor(hex: 0x0B0B0D)
        playAllButton.addAction { [weak self] in
            guard let self = self, !self.songs.isEmpty else { return }
            PlayerEngine.shared.play(self.songs, startAt: 0, shuffled: false)
        }
        shuffleAllButton.addAction { [weak self] in
            guard let self = self, !self.songs.isEmpty else { return }
            PlayerEngine.shared.play(self.songs, startAt: Int.random(in: 0..<self.songs.count), shuffled: true)
        }
        songActions.axis = .horizontal
        songActions.distribution = .fillEqually
        songActions.spacing = 10
        search.searchBarStyle = .minimal
        search.placeholder = "Buscar canción, artista o álbum"
        search.delegate = self
        search.autocapitalizationType = .none

        table.dataSource = self
        table.delegate = self
        table.keyboardDismissMode = .onDrag

        layout.minimumInteritemSpacing = 14
        layout.minimumLineSpacing = 18
        layout.sectionInset = UIEdgeInsets(top: 8, left: 20, bottom: 24, right: 20)
        grid.backgroundColor = .clear
        grid.dataSource = self
        grid.delegate = self
        grid.alwaysBounceVertical = true
        grid.keyboardDismissMode = .onDrag
        grid.register(AlbumCell.self, forCellWithReuseIdentifier: AlbumCell.id)
        grid.translatesAutoresizingMaskIntoConstraints = false

        emptyTitle.font = Fonts.body(17, .semibold); emptyTitle.numberOfLines = 0
        emptyBody.font = Fonts.body(14); emptyBody.numberOfLines = 0
        let es = UIStackView(arrangedSubviews: [emptyTitle, emptyBody])
        es.axis = .vertical; es.spacing = 6
        es.translatesAutoresizingMaskIntoConstraints = false
        emptyCard.contentView.addSubview(es)
        emptyCard.translatesAutoresizingMaskIntoConstraints = false

        let titleRow = UIStackView(arrangedSubviews: [titleLabel, importButton, flowButton])
        titleRow.alignment = .lastBaseline
        titleRow.spacing = 14
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = UIStackView(arrangedSubviews: [titleRow, countLabel, segments, search, songActions])
        header.axis = .vertical; header.spacing = 8
        header.setCustomSpacing(12, after: countLabel)
        header.translatesAutoresizingMaskIntoConstraints = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        for v in [table, grid, header, emptyCard, spinner] as [UIView] { view.addSubview(v) }

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            table.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 4),
            table.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            grid.topAnchor.constraint(equalTo: table.topAnchor),
            grid.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            emptyCard.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 16),
            emptyCard.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            emptyCard.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            es.leadingAnchor.constraint(equalTo: emptyCard.contentView.leadingAnchor, constant: 16),
            es.trailingAnchor.constraint(equalTo: emptyCard.contentView.trailingAnchor, constant: -16),
            es.topAnchor.constraint(equalTo: emptyCard.contentView.topAnchor, constant: 14),
            es.bottomAnchor.constraint(equalTo: emptyCard.contentView.bottomAnchor, constant: -14),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 40)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(libraryChanged), name: LibraryStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: PlayerEngine.changed, object: nil)
        applyListTheme()
        reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let w = view.safeAreaLayoutGuide.layoutFrame.width - 40
        let cols: CGFloat = w > 900 ? 5 : (w > 600 ? 4 : (w > 420 ? 3 : 2))
        let side = floor((w - (cols - 1) * 14) / cols)
        if layout.itemSize.width != side {
            layout.itemSize = CGSize(width: side, height: side + 46)
            layout.invalidateLayout()
        }
    }

    @objc private func libraryChanged() { reloadData() }
    @objc private func playerChanged() { if mode == .songs { table.reloadData() } }

    /// iPad: la barra lateral elige la vista (0 canciones, 1 álbumes, 2 artistas, 3 carpetas).
    var startMode: Int?
    func focusSearch() {
        loadViewIfNeeded()
        if mode != .songs { mode = .songs; segments.selectedSegmentIndex = 0; reloadData() }
        search.becomeFirstResponder()
    }
    func openCarousel() {
        let vc = CoverFlowViewController()
        vc.showsClose = true
        vc.modalPresentationStyle = .fullScreen
        vc.modalTransitionStyle = .crossDissolve
        present(vc, animated: true)
    }
    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        // Pellizco hacia afuera sobre los álbumes: se «abre» el carrusel.
        if g.state == .changed, g.scale > 1.35, presentedViewController == nil {
            g.isEnabled = false; g.isEnabled = true
            openCarousel()
        }
    }

    override func applyListTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        countLabel.textColor = theme.fg2
        flowButton.tintColor = theme.accentText
        importButton.tintColor = theme.accentText
        segments.tintColor = theme.accentText
        if #available(iOS 13.0, *) {
            segments.selectedSegmentTintColor = Theme.accent
            segments.setTitleTextAttributes([.foregroundColor: theme.fg], for: .normal)
            segments.setTitleTextAttributes([.foregroundColor: UIColor(hex: 0x0B0B0D)], for: .selected)
        }
        search.barStyle = theme.dark ? .black : .default
        search.keyboardAppearance = theme.dark ? .dark : .light
        if #available(iOS 13.0, *) {
            search.searchTextField.textColor = theme.fg
        } else if let field = search.value(forKey: "searchField") as? UITextField {
            field.textColor = theme.fg
        }
        emptyTitle.textColor = theme.fg
        emptyBody.textColor = theme.fg2
        spinner.color = theme.fg2
        table.indicatorStyle = theme.dark ? .white : .black
        table.reloadData()
        grid.reloadData()
    }

    private func reloadData() {
        let lib = LibraryStore.shared
        let q = (search.text ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        func match(_ s: String...) -> Bool { q.isEmpty || s.contains { $0.lowercased().contains(q) } }
        songs = lib.tracks.filter { match($0.title, $0.artist, $0.album) }
        albums = lib.albums.filter { match($0.title, $0.artist) }
        artists = lib.artists.filter { match($0.name) }
        let root = lib.folderContents(lib.documentsURL.path)
        folders = root.folders.filter { match(($0 as NSString).lastPathComponent) }
        folderTracks = root.tracks.filter { match($0.title, $0.artist, $0.album) }
        countLabel.text = lib.tracks.isEmpty ? " " :
            "\(lib.tracks.count) canciones · \(lib.syncedCount) de iTunes · \(lib.fileCount) en archivos"

        let empty = lib.tracks.isEmpty && !lib.isLoading
        emptyCard.isHidden = !empty
        if empty {
            if lib.syncedDenied {
                emptyTitle.text = "Sin permiso para tu música de iTunes"
                emptyBody.text = "Actívalo en Ajustes › Privacidad › Medios y Apple Music › MusicVox. Mientras, puedes copiar canciones a la carpeta de MusicVox desde la app Archivos o desde Finder/iTunes (Compartir archivos)."
            } else {
                emptyTitle.text = "Aún no hay música"
                emptyBody.text = "Sincroniza música desde Finder o iTunes, o toca «Importar» para traer canciones (MP3, M4A, FLAC, WAV…) desde la app Archivos, iCloud Drive o una memoria USB."
            }
        }
        if lib.isLoading && lib.tracks.isEmpty { spinner.startAnimating() } else { spinner.stopAnimating() }
        table.isHidden = empty || mode == .albums
        songActions.isHidden = empty || mode != .songs || songs.isEmpty
        playAllButton.setTitle(q.isEmpty ? "Reproducir todo" : "Reproducir \(songs.count)", for: .normal)
        grid.isHidden = empty || mode != .albums
        table.reloadData()
        grid.reloadData()
    }

    // MARK: Búsqueda
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) { reloadData() }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) { searchBar.resignFirstResponder() }

    // MARK: Tabla (canciones y artistas)
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch mode {
        case .songs: return songs.count
        case .artists: return artists.count
        case .folders: return folders.count + folderTracks.count
        case .albums: return 0
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        if mode == .songs {
            let t = songs[indexPath.row]
            cell.configure(t, showNumber: false, playing: PlayerEngine.shared.current?.id == t.id)
        } else if mode == .folders {
            if indexPath.row < folders.count {
                FolderViewController.configureFolder(cell, path: folders[indexPath.row])
            } else {
                let t = folderTracks[indexPath.row - folders.count]
                cell.configure(t, showNumber: false, playing: PlayerEngine.shared.current?.id == t.id)
            }
        } else {
            let a = artists[indexPath.row], theme = Theme.current
            cell.number.isHidden = true
            cell.art.isHidden = false
            cell.art.load(a.tracks.first, size: 44, fallback: a.name)
            cell.title.text = a.name
            cell.subtitle.text = "\(a.albumCount) \(a.albumCount == 1 ? "álbum" : "álbumes") · \(a.tracks.count) canciones"
            cell.time.text = nil
            cell.title.textColor = theme.fg
            cell.subtitle.textColor = theme.fg2
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if mode == .songs {
            PlayerEngine.shared.play(songs, startAt: indexPath.row)
        } else if mode == .folders {
            if indexPath.row < folders.count {
                navigationController?.pushViewController(FolderViewController(path: folders[indexPath.row]), animated: true)
            } else {
                PlayerEngine.shared.play(folderTracks, startAt: indexPath.row - folders.count)
            }
        } else {
            let a = artists[indexPath.row]
            navigationController?.pushViewController(ArtistViewController(name: a.name), animated: true)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        if mode == .songs { return queueActions([songs[indexPath.row]]) }
        if mode == .artists { return queueActions(artists[indexPath.row].tracks) }
        if mode == .folders && indexPath.row >= folders.count { return queueActions([folderTracks[indexPath.row - folders.count]]) }
        return nil
    }

    // MARK: Cuadrícula (álbumes)
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { albums.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: AlbumCell.id, for: indexPath) as! AlbumCell
        cell.configure(albums[indexPath.item], side: layout.itemSize.width)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        navigationController?.pushViewController(TrackListViewController.album(albums[indexPath.item]), animated: true)
    }
}

// MARK: - Álbum / artista

final class TrackListViewController: ListScreen, UITableViewDataSource, UITableViewDelegate {
    private let tracks: [Track]
    private let heading: String
    private let subheading: String
    private let numbered: Bool
    private lazy var table = styledTable()
    private let art = ArtworkView(radius: 14)
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let infoLabel = UILabel()
    private let playButton = PillButton(title: "Reproducir", height: 40)
    private let shuffleButton = PillButton(title: "Aleatorio", height: 40)
    /// Si existe, aparece «Editar» arriba a la derecha.
    var onEdit: (() -> Void)?
    var editTitle = "Editar"
    /// Si existe, aparece también como botón visible bajo «Reproducir».
    var headerEdit: String?
    /// Portada propia para el encabezado (listas); si no hay, se usa la carátula de la primera canción.
    var coverLoader: ((CGFloat, @escaping (UIImage) -> Void) -> Void)?

    /// Pantalla de un álbum, con acceso a sus datos y carátula.
    static func album(_ a: Album) -> TrackListViewController {
        let vc = TrackListViewController(title: a.title, subtitle: a.artist, tracks: a.tracks, numbered: true)
        let tracks = a.tracks
        vc.editTitle = "Datos"
        vc.headerEdit = "Editar datos y carátula"
        vc.onEdit = { [weak vc] in vc?.navigationController?.pushViewController(AlbumMetadataViewController(tracks: tracks), animated: true) }
        return vc
    }

    init(title: String, subtitle: String, tracks: [Track], numbered: Bool) {
        self.heading = title; self.subheading = subtitle; self.tracks = tracks; self.numbered = numbered
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        table.dataSource = self
        table.delegate = self
        view.addSubview(table)
        let g = view.safeAreaLayoutGuide
        tableLeading = table.leadingAnchor.constraint(equalTo: g.leadingAnchor)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor),
            tableLeading!,
            table.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        titleLabel.text = heading; titleLabel.font = Fonts.body(22, .bold); titleLabel.numberOfLines = 2; titleLabel.textAlignment = .center
        subtitleLabel.text = subheading; subtitleLabel.font = Fonts.body(16, .medium); subtitleLabel.textAlignment = .center
        let total = tracks.reduce(0) { $0 + $1.duration }
        let synced = tracks.filter { $0.isSynced }.count
        let cloud = tracks.filter { $0.isCloud }.count
        let origin = cloud == tracks.count ? "Nube" : cloud > 0 ? "Con canciones en la nube" : synced == tracks.count ? "iTunes" : (synced == 0 ? "Archivos" : "iTunes y archivos")
        infoLabel.text = "\(tracks.count) canciones · \(Int(total / 60)) min · \(origin)"
        infoLabel.font = Fonts.body(12); infoLabel.textAlignment = .center
        if let loader = coverLoader {
            loader(440) { [weak self] img in self?.art.image = img }
        } else {
            art.load(tracks.first, size: 220, fallback: heading)
        }
        playButton.isOn = true
        playButton.addAction { [weak self] in guard let s = self else { return }; PlayerEngine.shared.play(s.tracks) }
        shuffleButton.addAction { [weak self] in
            guard let s = self, !s.tracks.isEmpty else { return }
            PlayerEngine.shared.play(s.tracks, startAt: Int.random(in: 0..<s.tracks.count), shuffled: true)
        }
        let buttons = UIStackView(arrangedSubviews: [playButton, shuffleButton])
        buttons.spacing = 12; buttons.distribution = .fillEqually
        let header = UIStackView(arrangedSubviews: [art, titleLabel, subtitleLabel, infoLabel, buttons])
        header.axis = .vertical; header.spacing = 6; header.alignment = .center
        if let text = headerEdit {
            let edit = PillButton(title: text, height: 36)
            edit.addAction { [weak self] in self?.onEdit?() }
            header.addArrangedSubview(edit)
            header.setCustomSpacing(10, after: buttons)
            edit.widthAnchor.constraint(equalToConstant: 280).isActive = true
        }
        if cloud > 0 {
            let off = PillButton(title: "", height: 36)
            off.addAction { [weak self] in self?.toggleOffline() }
            header.addArrangedSubview(off)
            header.setCustomSpacing(10, after: header.arrangedSubviews[header.arrangedSubviews.count - 2])
            off.widthAnchor.constraint(equalToConstant: 280).isActive = true
            offlineButton = off
            updateOfflineButton()
            NotificationCenter.default.addObserver(self, selector: #selector(cloudChanged), name: CloudStore.changed, object: nil)
        }
        header.setCustomSpacing(16, after: art)
        header.setCustomSpacing(14, after: infoLabel)
        header.translatesAutoresizingMaskIntoConstraints = false
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: headerHeight))
        container.addSubview(header)
        headerContainer = container
        headerStack = header
        artW = art.widthAnchor.constraint(equalToConstant: 220)
        artH = art.heightAnchor.constraint(equalToConstant: 220)
        NSLayoutConstraint.activate([
            artW!, artH!,
            buttons.widthAnchor.constraint(equalToConstant: 280),
            header.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            header.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            header.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 20)
        ])
        table.tableHeaderView = container
        if onEdit != nil {
            let b = UIBarButtonItem(title: editTitle, style: .plain, target: self, action: #selector(editTapped))
            navigationItem.rightBarButtonItem = b
        }
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(libraryChanged), name: LibraryStore.changed, object: nil)
        applyListTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private var offlineButton: PillButton?
    private var headerHeight: CGFloat { 400 + (headerEdit == nil ? 0 : 46) + (offlineButton == nil ? 0 : 46) }

    private var cloudTracks: [Track] { tracks.filter { $0.isCloud } }
    private var allPinned: Bool { let c = cloudTracks; return !c.isEmpty && c.allSatisfy { CloudStore.shared.isPinned($0.id) } }

    private func updateOfflineButton() {
        guard let b = offlineButton else { return }
        let c = cloudTracks
        let ready = c.filter { CloudStore.shared.isPinned($0.id) && !$0.isRemote }.count
        let title: String
        if allPinned { title = ready < c.count ? "Bajando sin conexión… \(ready) de \(c.count)" : "✓ Sin conexión · quitar" }
        else { title = "Dejar sin conexión (\(c.count))" }
        b.setTitle(title, for: .normal)
        b.isOn = allPinned
    }

    private func toggleOffline() {
        if allPinned { CloudStore.shared.unpin(cloudTracks) } else { CloudStore.shared.pin(cloudTracks) }
        updateOfflineButton()
        table.reloadData()
    }

    @objc private func cloudChanged() { updateOfflineButton(); table.reloadData() }

    private var tableLeading: NSLayoutConstraint?
    private var headerContainer: UIView?
    private var headerStack: UIStackView?
    private var artW: NSLayoutConstraint?, artH: NSLayoutConstraint?

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let container = headerContainer else { return }
        // iPad con espacio: portada y datos a la izquierda, canciones a la derecha.
        let side = traitCollection.userInterfaceIdiom == .pad && view.bounds.width >= 640
        let artSide: CGFloat = side ? 280 : 220
        if artW?.constant != artSide { artW?.constant = artSide; artH?.constant = artSide }
        if side {
            if table.tableHeaderView === container { table.tableHeaderView = nil }
            if container.superview !== view { view.addSubview(container) }
            let w: CGFloat = 330
            let h = (headerStack?.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height ?? 440) + 16
            let s = view.safeAreaInsets
            container.frame = CGRect(x: s.left + 8, y: s.top + 4, width: w, height: h)
            if tableLeading?.constant != w + 16 { tableLeading?.constant = w + 16 }
        } else {
            if tableLeading?.constant != 0 { tableLeading?.constant = 0 }
            if table.tableHeaderView !== container {
                container.removeFromSuperview()
                container.frame = CGRect(x: 0, y: 0, width: table.bounds.width, height: headerHeight)
                table.tableHeaderView = container
            } else if container.frame.width != table.bounds.width {
                container.frame.size.width = table.bounds.width
                table.tableHeaderView = container
            }
        }
    }

    @objc private func playerChanged() { table.reloadData() }
    @objc private func editTapped() { onEdit?() }

    @objc private func libraryChanged() {
        // Tras editar datos o carátula.
        if numbered, let t = tracks.first {
            titleLabel.text = t.album
            subtitleLabel.text = t.albumArtist
            art.load(t, size: 220, fallback: t.album)
        }
        table.reloadData()
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        queueActions([tracks[indexPath.row]])
    }

    override func applyListTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        subtitleLabel.textColor = theme.accentText
        infoLabel.textColor = theme.fg3
        table.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { tracks.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        let t = tracks[indexPath.row]
        cell.configure(t, showNumber: numbered, playing: PlayerEngine.shared.current?.id == t.id)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        PlayerEngine.shared.play(tracks, startAt: indexPath.row)
    }
}

/// Navegación con barra transparente sobre el fondo STG.
final class GlassNavigationController: UINavigationController {
    override var childForStatusBarStyle: UIViewController? { topViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationBar.setBackgroundImage(UIImage(), for: .default)
        navigationBar.shadowImage = UIImage()
        navigationBar.isTranslucent = true
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Settings.changed, object: nil)
        applyTheme()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func applyTheme() {
        navigationBar.tintColor = Theme.current.accentText
        navigationBar.barStyle = Theme.current.dark ? .black : .default
    }
}


/// Una carpeta dentro de los archivos de MusicVox.
final class FolderViewController: ListScreen, UITableViewDataSource, UITableViewDelegate {
    private let path: String
    private lazy var table = styledTable()
    private var folders: [String] = []
    private var tracks: [Track] = []

    init(path: String) {
        self.path = path
        super.init(nibName: nil, bundle: nil)
        title = (path as NSString).lastPathComponent
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    static func configureFolder(_ cell: TrackCell, path: String) {
        let theme = Theme.current
        let c = LibraryStore.shared.folderContents(path)
        cell.number.isHidden = true
        cell.art.isHidden = false
        cell.art.image = Icons.folder(theme.accentText)
        cell.art.contentMode = .center
        cell.title.text = (path as NSString).lastPathComponent
        var parts: [String] = []
        if !c.folders.isEmpty { parts.append("\(c.folders.count) carpetas") }
        if !c.tracks.isEmpty { parts.append("\(c.tracks.count) canciones") }
        cell.subtitle.text = parts.joined(separator: " · ")
        cell.time.text = nil
        cell.title.textColor = theme.fg
        cell.subtitle.textColor = theme.fg2
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        table.dataSource = self
        table.delegate = self
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Reproducir", style: .plain, target: self, action: #selector(playAll))
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: LibraryStore.changed, object: nil)
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func reload() {
        let c = LibraryStore.shared.folderContents(path)
        folders = c.folders; tracks = c.tracks
        table.reloadData()
    }

    /// Reproduce todo lo de esta carpeta y sus subcarpetas.
    @objc private func playAll() {
        let prefix = path + "/"
        let all = LibraryStore.shared.tracks.filter { ($0.folderPath ?? "") == path || ($0.folderPath ?? "").hasPrefix(prefix) }
            .sorted { (($0.folderPath ?? ""), $0.trackNumber, $0.title) < (($1.folderPath ?? ""), $1.trackNumber, $1.title) }
        PlayerEngine.shared.play(all)
    }

    override func applyListTheme() { table.reloadData() }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { folders.count + tracks.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        if indexPath.row < folders.count {
            FolderViewController.configureFolder(cell, path: folders[indexPath.row])
        } else {
            let t = tracks[indexPath.row - folders.count]
            cell.art.contentMode = .scaleAspectFill
            cell.configure(t, showNumber: false, playing: PlayerEngine.shared.current?.id == t.id)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < folders.count {
            navigationController?.pushViewController(FolderViewController(path: folders[indexPath.row]), animated: true)
        } else {
            PlayerEngine.shared.play(tracks, startAt: indexPath.row - folders.count)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        indexPath.row >= folders.count ? queueActions([tracks[indexPath.row - folders.count]]) : nil
    }
}

// MARK: - Artista (álbumes en cuadrícula, como Apple Music)

final class ArtistHeaderView: UICollectionReusableView {
    static let id = "artistHeader"
    let name = UILabel(), info = UILabel(), albumsLabel = UILabel()
    let play = PillButton(title: "Reproducir", height: 40)
    let shuffle = PillButton(title: "Aleatorio", height: 40)
    override init(frame: CGRect) {
        super.init(frame: frame)
        name.font = Fonts.title(30); name.numberOfLines = 2
        info.font = Fonts.body(13)
        albumsLabel.font = Fonts.body(13, .semibold); albumsLabel.text = "ÁLBUMES"
        play.isOn = true
        let buttons = UIStackView(arrangedSubviews: [play, shuffle]); buttons.spacing = 12; buttons.distribution = .fillEqually
        let s = UIStackView(arrangedSubviews: [name, info, buttons, albumsLabel])
        s.axis = .vertical; s.spacing = 4
        s.setCustomSpacing(16, after: info); s.setCustomSpacing(22, after: buttons)
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: leadingAnchor), s.trailingAnchor.constraint(equalTo: trailingAnchor),
            s.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            buttons.widthAnchor.constraint(lessThanOrEqualToConstant: 360)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
}

final class ArtistFooterView: UICollectionReusableView {
    static let id = "artistFooter"
    let all = PillButton(title: "Ver todas las canciones", height: 40)
    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(all)
        NSLayoutConstraint.activate([
            all.leadingAnchor.constraint(equalTo: leadingAnchor), all.trailingAnchor.constraint(equalTo: trailingAnchor),
            all.topAnchor.constraint(equalTo: topAnchor, constant: 12)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
}

final class ArtistViewController: ListScreen, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private let name: String
    private var tracks: [Track] = []
    private var albums: [Album] = []
    private let layout = UICollectionViewFlowLayout()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)

    init(name: String) {
        self.name = name
        super.init(nibName: nil, bundle: nil)
        title = name
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        grid.backgroundColor = .clear
        grid.dataSource = self; grid.delegate = self
        grid.alwaysBounceVertical = true
        grid.register(AlbumCell.self, forCellWithReuseIdentifier: AlbumCell.id)
        grid.register(ArtistHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: ArtistHeaderView.id)
        grid.register(ArtistFooterView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionFooter, withReuseIdentifier: ArtistFooterView.id)
        grid.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(grid)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: view.topAnchor),
            grid.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        layout.sectionInset = UIEdgeInsets(top: 4, left: 20, bottom: 24, right: 20)
        layout.minimumInteritemSpacing = 14
        layout.minimumLineSpacing = 20
        NotificationCenter.default.addObserver(self, selector: #selector(load), name: LibraryStore.changed, object: nil)
        load()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let w = view.safeAreaLayoutGuide.layoutFrame.width - 40
        let cols: CGFloat = w > 900 ? 5 : (w > 600 ? 4 : (w > 420 ? 3 : 2))
        let side = floor((w - (cols - 1) * 14) / cols)
        if layout.itemSize.width != side {
            layout.itemSize = CGSize(width: side, height: side + 46)
            layout.headerReferenceSize = CGSize(width: w, height: 210)
            layout.footerReferenceSize = CGSize(width: w, height: 60)
            layout.invalidateLayout()
        }
    }

    @objc private func load() {
        let lib = LibraryStore.shared
        tracks = lib.artists.first { $0.name == name }?.tracks ?? []
        let ids = Set(tracks.map { $0.id })
        let year: (Album) -> Int = { $0.tracks.map { $0.year }.first { $0 > 0 } ?? 0 }
        // Los más recientes primero, como Apple Music.
        albums = lib.albums.filter { $0.tracks.contains { ids.contains($0.id) } }
            .sorted { (year($0), $1.title.lowercased()) > (year($1), $0.title.lowercased()) }
        grid.reloadData()
    }

    override func applyListTheme() { grid.reloadData() }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { albums.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let c = collectionView.dequeueReusableCell(withReuseIdentifier: AlbumCell.id, for: indexPath) as! AlbumCell
        c.configure(albums[indexPath.item], side: layout.itemSize.width, showYear: true)
        return c
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        navigationController?.pushViewController(TrackListViewController.album(albums[indexPath.item]), animated: true)
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        let theme = Theme.current
        if kind == UICollectionView.elementKindSectionFooter {
            let f = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: ArtistFooterView.id, for: indexPath) as! ArtistFooterView
            f.all.removeTarget(nil, action: nil, for: .allEvents)
            f.all.addAction { [weak self] in
                guard let self = self else { return }
                self.navigationController?.pushViewController(TrackListViewController(title: self.name, subtitle: "Todas las canciones", tracks: self.tracks, numbered: false), animated: true)
            }
            return f
        }
        let h = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: ArtistHeaderView.id, for: indexPath) as! ArtistHeaderView
        h.name.text = name
        let n = tracks.count, m = albums.count
        h.info.text = "\(m) \(m == 1 ? "álbum" : "álbumes") · \(n) \(n == 1 ? "canción" : "canciones")"
        h.name.textColor = theme.fg; h.info.textColor = theme.fg2; h.albumsLabel.textColor = theme.fg2
        h.play.removeTarget(nil, action: nil, for: .allEvents)
        h.shuffle.removeTarget(nil, action: nil, for: .allEvents)
        h.play.addAction { [weak self] in guard let s = self else { return }; PlayerEngine.shared.play(s.tracks) }
        h.shuffle.addAction { [weak self] in
            guard let s = self, !s.tracks.isEmpty else { return }
            PlayerEngine.shared.play(s.tracks, startAt: Int.random(in: 0..<s.tracks.count), shuffled: true)
        }
        return h
    }
}
