import UIKit
import MediaPlayer

// MARK: - Listas inteligentes

struct SmartRule: Codable {
    enum Field: String, Codable, CaseIterable {
        case title, artist, album, genre, year, plays, addedDays, playedDays, source, duration
        var label: String {
            switch self {
            case .title: return "Título"
            case .artist: return "Artista"
            case .album: return "Álbum"
            case .genre: return "Género"
            case .year: return "Año"
            case .plays: return "Reproducciones"
            case .addedDays: return "Días desde que se agregó"
            case .playedDays: return "Días sin escucharse"
            case .source: return "Origen (itunes / archivo / nube)"
            case .duration: return "Duración (minutos)"
            }
        }
        var numeric: Bool { [.year, .plays, .addedDays, .playedDays, .duration].contains(self) }
    }
    enum Op: String, Codable, CaseIterable {
        case contains, notContains, equals, greater, less
        var label: String {
            switch self {
            case .contains: return "contiene"
            case .notContains: return "no contiene"
            case .equals: return "es"
            case .greater: return "mayor que"
            case .less: return "menor que"
            }
        }
    }
    var field: Field
    var op: Op
    var value: String

    func matches(_ t: Track) -> Bool {
        let stats = PlayStats.shared
        if field.numeric {
            let v: Double
            switch field {
            case .year: v = Double(t.year)
            case .plays: v = Double(stats.plays(t.id))
            case .addedDays: v = Date().timeIntervalSince(t.dateAdded) / 86400
            case .playedDays: v = stats.lastPlayed(t.id).map { Date().timeIntervalSince($0) / 86400 } ?? 100_000
            default: v = t.duration / 60
            }
            let x = Double(value.replacingOccurrences(of: ",", with: ".")) ?? 0
            switch op {
            case .greater: return v > x
            case .less: return v < x
            case .notContains: return abs(v - x) > 0.5
            default: return abs(v - x) < 0.5
            }
        }
        let text: String
        switch field {
        case .title: text = t.title
        case .artist: text = t.artist + " " + t.albumArtist
        case .album: text = t.album
        case .genre: text = t.genre
        default: text = t.isCloud ? "nube" : t.isSynced ? "itunes" : "archivo"
        }
        let a = Similarity.normalize(text), b = Similarity.normalize(value)
        switch op {
        case .contains: return a.contains(b)
        case .notContains: return !a.contains(b)
        case .equals: return a == b
        case .greater: return a > b
        case .less: return a < b
        }
    }
}

struct SmartPlaylist: Codable {
    enum Sort: String, Codable, CaseIterable {
        case random, mostPlayed, recentlyAdded, recentlyPlayed, title, artist
        var label: String {
            switch self {
            case .random: return "Al azar"
            case .mostPlayed: return "Más escuchadas"
            case .recentlyAdded: return "Agregadas recientemente"
            case .recentlyPlayed: return "Escuchadas recientemente"
            case .title: return "Título"
            case .artist: return "Artista"
            }
        }
    }
    var id = UUID().uuidString
    var name: String
    var rules: [SmartRule]
    var matchAll = true
    var limit: Int = 0
    var sort: Sort = .random

    func tracks(from all: [Track]) -> [Track] {
        var list = rules.isEmpty ? all : all.filter { t in matchAll ? rules.allSatisfy { $0.matches(t) } : rules.contains { $0.matches(t) } }
        let s = PlayStats.shared
        switch sort {
        case .random: list.shuffle()
        case .mostPlayed: list.sort { s.plays($0.id) > s.plays($1.id) }
        case .recentlyAdded: list.sort { $0.dateAdded > $1.dateAdded }
        case .recentlyPlayed: list.sort { (s.lastPlayed($0.id) ?? .distantPast) > (s.lastPlayed($1.id) ?? .distantPast) }
        case .title: list.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .artist: list.sort { ($0.artist, $0.album, $0.trackNumber) < ($1.artist, $1.album, $1.trackNumber) }
        }
        return limit > 0 ? Array(list.prefix(limit)) : list
    }

    /// Canciones para armar la portada: las que cumplen las reglas, de las más escuchadas a las
    /// más nuevas (sin azar, para que la portada sea siempre la misma).
    func coverTracks(from all: [Track]) -> [Track] {
        let s = PlayStats.shared
        var list = rules.isEmpty ? all : all.filter { t in matchAll ? rules.allSatisfy { $0.matches(t) } : rules.contains { $0.matches(t) } }
        list.sort { a, b in
            let pa = s.plays(a.id), pb = s.plays(b.id)
            return pa != pb ? pa > pb : a.dateAdded > b.dateAdded
        }
        return Array(list.prefix(200))
    }
}

final class PlaylistStore {
    static let shared = PlaylistStore()
    static let changed = Notification.Name("MusicVoxPlaylistsChanged")
    private(set) var smart: [SmartPlaylist] = []
    var manual: [ManualPlaylist] = []
    private let url: URL

    private init() {
        manual = PlaylistStore.loadManual()
        url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("smart.json")
        if let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode([SmartPlaylist].self, from: d) {
            smart = s
        } else {
            smart = [
                SmartPlaylist(name: "Más escuchadas", rules: [SmartRule(field: .plays, op: .greater, value: "2")], limit: 50, sort: .mostPlayed),
                SmartPlaylist(name: "Agregadas este mes", rules: [SmartRule(field: .addedDays, op: .less, value: "30")], sort: .recentlyAdded),
                SmartPlaylist(name: "Nunca escuchadas", rules: [SmartRule(field: .plays, op: .equals, value: "0")], limit: 100, sort: .random),
                SmartPlaylist(name: "Mis archivos", rules: [SmartRule(field: .source, op: .equals, value: "archivo")], sort: .artist)
            ]
            save()
        }
    }

    func upsert(_ p: SmartPlaylist) {
        if let i = smart.firstIndex(where: { $0.id == p.id }) { smart[i] = p } else { smart.append(p) }
        save()
    }

    func delete(_ id: String) { smart.removeAll { $0.id == id }; save() }

    private func save() {
        if let d = try? JSONEncoder().encode(smart) { try? d.write(to: url, options: .atomic) }
        NotificationCenter.default.post(name: PlaylistStore.changed, object: nil)
    }

    /// Listas creadas en iTunes/Finder y sincronizadas al equipo.
    var itunesPlaylists: [MPMediaPlaylist] {
        guard MPMediaLibrary.authorizationStatus() == .authorized else { return [] }
        return (MPMediaQuery.playlists().collections as? [MPMediaPlaylist] ?? []).filter { !$0.items.isEmpty }
    }
}

// MARK: - Pantalla de listas

final class PlaylistsViewController: ListScreen, UITableViewDataSource, UITableViewDelegate {
    private lazy var table = styledTable()
    private let titleLabel = UILabel()
    private let addButton = UIButton(type: .system)
    private var itunes: [MPMediaPlaylist] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Listas"
        titleLabel.font = Fonts.title(32)
        addButton.setTitle("+ Nueva", for: .normal)
        addButton.titleLabel?.font = Fonts.body(16, .semibold)
        addButton.addAction { [weak self] in self?.newList() }
        let header = UIStackView(arrangedSubviews: [titleLabel, addButton])
        header.alignment = .lastBaseline
        header.translatesAutoresizingMaskIntoConstraints = false
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 62
        view.addSubview(table)
        view.addSubview(header)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            table.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            table.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PlaylistStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: LibraryStore.changed, object: nil)
        reload()
        applyListTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        table.reloadData()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func reload() {
        itunes = PlaylistStore.shared.itunesPlaylists
        table.reloadData()
    }

    override func applyListTheme() {
        titleLabel.textColor = Theme.current.fg
        addButton.tintColor = Theme.current.accentText
        table.reloadData()
    }

    private func edit(_ p: SmartPlaylist?) {
        navigationController?.pushViewController(SmartPlaylistEditor(playlist: p), animated: true)
    }

    private func newList() {
        let a = UIAlertController(title: "Nueva lista", message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Lista normal", style: .default) { [weak self] _ in
            guard let s = self else { return }
            PlaylistPicker.askName(on: s, title: "Lista nueva", current: "") { name in
                let p = PlaylistStore.shared.createManual(name: name)
                s.navigationController?.pushViewController(ManualPlaylistViewController(id: p.id), animated: true)
            }
        })
        a.addAction(UIAlertAction(title: "Lista inteligente", style: .default) { [weak self] _ in self?.edit(nil) })
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = addButton
        a.popoverPresentationController?.sourceRect = addButton.bounds
        present(a, animated: true)
    }

    // Secciones: 0 mis listas, 1 inteligentes, 2 de iTunes.
    func numberOfSections(in tableView: UITableView) -> Int { 3 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return PlaylistStore.shared.manual.count
        case 1: return PlaylistStore.shared.smart.count
        default: return itunes.count
        }
    }

    private func sectionEmpty(_ section: Int) -> Bool { self.tableView(table, numberOfRowsInSection: section) == 0 }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        if sectionEmpty(section) { return nil }
        let l = UILabel()
        l.text = ["    MIS LISTAS", "    INTELIGENTES", "    DE ITUNES"][section]
        l.font = Fonts.body(13, .semibold)
        l.textColor = Theme.current.fg2
        return l
    }
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat { sectionEmpty(section) ? 0 : 34 }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        let theme = Theme.current
        cell.number.isHidden = true
        cell.art.isHidden = false
        cell.time.text = nil
        let all = LibraryStore.shared.tracks
        if indexPath.section == 0 {
            let p = PlaylistStore.shared.manual[indexPath.row]
            let n = p.tracks.count
            cell.title.text = p.name
            cell.subtitle.text = "\(n) \(n == 1 ? "canción" : "canciones")"
            cell.art.image = nil
            let pid = p.id
            cell.tag = pid.hashValue
            PlaylistCover.load(p, size: 88) { [weak cell] img in
                if cell?.tag == pid.hashValue { cell?.art.image = img }
            }
        } else if indexPath.section == 1 {
            let p = PlaylistStore.shared.smart[indexPath.row]
            let list = p.tracks(from: all)
            cell.title.text = p.name
            cell.subtitle.text = "Inteligente · \(list.count) canciones"
            cell.art.image = nil
            let pid = p.id
            cell.tag = pid.hashValue
            PlaylistCover.load(p, size: 88) { [weak cell] img in
                if cell?.tag == pid.hashValue { cell?.art.image = img }
            }
        } else {
            let p = itunes[indexPath.row]
            cell.title.text = p.name ?? "Lista"
            cell.subtitle.text = "iTunes · \(p.count) canciones"
            cell.art.load(LibraryStore.shared.tracks(for: Array(p.items.prefix(1))).first, size: 44, fallback: p.name ?? "♪")
        }
        cell.title.textColor = theme.fg
        cell.subtitle.textColor = theme.fg2
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 {
            let p = PlaylistStore.shared.manual[indexPath.row]
            navigationController?.pushViewController(ManualPlaylistViewController(id: p.id), animated: true)
            return
        }
        let vc: TrackListViewController
        if indexPath.section == 1 {
            let p = PlaylistStore.shared.smart[indexPath.row]
            vc = TrackListViewController(title: p.name, subtitle: "Lista inteligente", tracks: p.tracks(from: LibraryStore.shared.tracks), numbered: false)
            vc.onEdit = { [weak self] in self?.edit(p) }
            vc.coverLoader = { size, done in PlaylistCover.load(p, size: size, completion: done) }
        } else {
            let p = itunes[indexPath.row]
            vc = TrackListViewController(title: p.name ?? "Lista", subtitle: "Lista de iTunes", tracks: LibraryStore.shared.tracks(for: p.items), numbered: false)
        }
        navigationController?.pushViewController(vc, animated: true)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        if indexPath.section == 0 {
            let p = PlaylistStore.shared.manual[indexPath.row]
            let del = UIContextualAction(style: .destructive, title: "Borrar") { _, _, done in
                PlaylistStore.shared.deleteManual(p.id); done(true)
            }
            return UISwipeActionsConfiguration(actions: [del])
        }
        guard indexPath.section == 1 else { return nil }
        let p = PlaylistStore.shared.smart[indexPath.row]
        let del = UIContextualAction(style: .destructive, title: "Borrar") { _, _, done in
            PlaylistStore.shared.delete(p.id); done(true)
        }
        let edit = UIContextualAction(style: .normal, title: "Editar") { [weak self] _, _, done in self?.edit(p); done(true) }
        edit.backgroundColor = Theme.accent
        return UISwipeActionsConfiguration(actions: [del, edit])
    }
}

/// Editor de lista inteligente: nombre, reglas, todas/cualquiera, límite y orden.
final class SmartPlaylistEditor: BaseViewController, UITextFieldDelegate {
    private var playlist: SmartPlaylist
    private let isNew: Bool
    private let titleLabel = UILabel()
    private let nameField = UITextField()
    private let matchControl = UISegmentedControl(items: ["Cumple todas", "Cumple alguna"])
    private let rulesStack = UIStackView()
    private var limitPills: [(PillButton, Int)] = []
    private let sortButton = PillButton(title: "", height: 40)
    private let preview = UILabel()
    private var sections: [UILabel] = []

    init(playlist: SmartPlaylist?) {
        self.isNew = playlist == nil
        self.playlist = playlist ?? SmartPlaylist(name: "", rules: [SmartRule(field: .artist, op: .contains, value: "")])
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = isNew ? "Nueva lista" : "Editar lista"
        titleLabel.font = Fonts.title(28)
        stack.addArrangedSubview(titleLabel)
        nameField.placeholder = "Nombre de la lista"
        nameField.text = playlist.name
        nameField.font = Fonts.body(18, .semibold)
        nameField.delegate = self
        nameField.returnKeyType = .done
        nameField.heightAnchor.constraint(equalToConstant: 40).isActive = true
        stack.addArrangedSubview(glassCard(nameField))

        stack.addArrangedSubview(section("Reglas"))
        matchControl.selectedSegmentIndex = playlist.matchAll ? 0 : 1
        matchControl.addAction(for: .valueChanged) { [weak self] in
            guard let s = self else { return }
            s.playlist.matchAll = s.matchControl.selectedSegmentIndex == 0
            s.updatePreview()
        }
        stack.addArrangedSubview(matchControl)
        rulesStack.axis = .vertical; rulesStack.spacing = 8
        stack.addArrangedSubview(rulesStack)
        let addRule = PillButton(title: "+ Agregar regla", height: 38)
        addRule.addAction { [weak self] in
            self?.playlist.rules.append(SmartRule(field: .genre, op: .contains, value: ""))
            self?.buildRules()
        }
        stack.addArrangedSubview(addRule)

        stack.addArrangedSubview(section("Límite"))
        stack.addArrangedSubview(pillGrid([("Sin límite", 0), ("25", 25), ("50", 50), ("100", 100)].map { (n, v) in
            let b = PillButton(title: n)
            b.addAction { [weak self] in self?.playlist.limit = v; self?.refreshPills() }
            limitPills.append((b, v))
            return b
        }, columns: 4))
        stack.addArrangedSubview(section("Orden"))
        sortButton.addAction { [weak self] in self?.chooseSort() }
        stack.addArrangedSubview(sortButton)

        preview.font = Fonts.body(13)
        stack.addArrangedSubview(preview)
        let save = PillButton(title: "Guardar lista", height: 44)
        save.isOn = true
        save.addAction { [weak self] in self?.save() }
        stack.setCustomSpacing(20, after: preview)
        stack.addArrangedSubview(save)

        buildRules()
        refreshPills()
        applyTheme()
    }

    private func section(_ text: String) -> UILabel {
        let l = makeSection(text)
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(22, after: last) }
        sections.append(l)
        return l
    }

    private func buildRules() {
        rulesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let theme = Theme.current
        for (i, r) in playlist.rules.enumerated() {
            let field = PillButton(title: r.field.label, height: 34)
            field.titleLabel?.font = Fonts.body(12, .semibold)
            field.titleLabel?.adjustsFontSizeToFitWidth = true
            field.addAction { [weak self] in self?.chooseField(i) }
            let op = PillButton(title: r.op.label, height: 34)
            op.titleLabel?.font = Fonts.body(12, .semibold)
            op.addAction { [weak self] in self?.chooseOp(i) }
            let value = UITextField()
            value.text = r.value
            value.placeholder = r.field.numeric ? "número" : "texto"
            value.keyboardType = r.field.numeric ? .decimalPad : .default
            value.font = Fonts.body(15)
            value.textColor = theme.fg
            value.keyboardAppearance = theme.dark ? .dark : .light
            value.autocapitalizationType = .none
            value.addAction(for: .editingChanged) { [weak self, weak value] in
                guard let s = self, s.playlist.rules.indices.contains(i) else { return }
                s.playlist.rules[i].value = value?.text ?? ""
                s.updatePreview()
            }
            let remove = UIButton(type: .system)
            remove.setTitle("Quitar", for: .normal)
            remove.titleLabel?.font = Fonts.body(13, .semibold)
            remove.tintColor = theme.accentText
            remove.addAction { [weak self] in
                guard let s = self, s.playlist.rules.indices.contains(i) else { return }
                s.playlist.rules.remove(at: i)
                s.buildRules()
            }
            let top = UIStackView(arrangedSubviews: [field, op])
            top.spacing = 8; top.distribution = .fillEqually
            let bottom = UIStackView(arrangedSubviews: [value, remove])
            bottom.spacing = 8
            remove.setContentHuggingPriority(.required, for: .horizontal)
            bottom.heightAnchor.constraint(equalToConstant: 36).isActive = true
            let v = UIStackView(arrangedSubviews: [top, bottom])
            v.axis = .vertical; v.spacing = 6
            rulesStack.addArrangedSubview(glassCard(v, padding: UIEdgeInsets(top: 10, left: 12, bottom: 6, right: 12)))
        }
        updatePreview()
    }

    private func choose<T>(_ title: String, _ options: [T], _ label: (T) -> String, _ pick: @escaping (T) -> Void) {
        let a = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
        for o in options { a.addAction(UIAlertAction(title: label(o), style: .default) { _ in pick(o) }) }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = view
        a.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(a, animated: true)
    }

    private func chooseField(_ i: Int) {
        choose("Campo", SmartRule.Field.allCases, { $0.label }) { [weak self] f in
            guard let s = self else { return }
            s.playlist.rules[i].field = f
            if f.numeric && [.contains, .notContains].contains(s.playlist.rules[i].op) { s.playlist.rules[i].op = .greater }
            s.buildRules()
        }
    }

    private func chooseOp(_ i: Int) {
        let numeric = playlist.rules[i].field.numeric
        let ops: [SmartRule.Op] = numeric ? [.equals, .greater, .less] : [.contains, .notContains, .equals]
        choose("Condición", ops, { $0.label }) { [weak self] o in self?.playlist.rules[i].op = o; self?.buildRules() }
    }

    private func chooseSort() {
        choose("Orden", SmartPlaylist.Sort.allCases, { $0.label }) { [weak self] s in self?.playlist.sort = s; self?.refreshPills() }
    }

    private func refreshPills() {
        limitPills.forEach { $0.0.isOn = $0.1 == playlist.limit }
        sortButton.setTitle("Orden: \(playlist.sort.label)", for: .normal)
        updatePreview()
    }

    private func updatePreview() {
        preview.text = "Coinciden \(playlist.tracks(from: LibraryStore.shared.tracks).count) canciones."
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }

    private func save() {
        view.endEditing(true)
        playlist.name = nameField.text?.nonEmpty ?? "Lista \(PlaylistStore.shared.smart.count + 1)"
        PlaylistStore.shared.upsert(playlist)
        navigationController?.popToRootViewController(animated: true)
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        nameField.textColor = theme.fg
        nameField.keyboardAppearance = theme.dark ? .dark : .light
        sections.forEach { $0.textColor = theme.fg2 }
        preview.textColor = theme.accentText
        matchControl.tintColor = theme.accentText
    }
}

/// Portada generada para mezclas y listas inteligentes, con los colores de la paleta.
enum MixArt {
    static func image(_ name: String, size: CGFloat) -> UIImage {
        let pal = Settings.shared.palette
        let h = CGFloat(name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % 100) / 100
        let s = CGSize(width: size, height: size)
        return UIGraphicsImageRenderer(size: s).image { ctx in
            let colors = [pal.color(0.3 + h * 0.2).cgColor, pal.color(0.75 + h * 0.25).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
            }
            let glow = [UIColor(white: 1, alpha: 0.35).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glow, locations: [0, 1]) {
                ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: size * 0.75, y: size * 0.25), startRadius: 0,
                                                 endCenter: CGPoint(x: size * 0.75, y: size * 0.25), endRadius: size * 0.7, options: [])
            }
        }
    }
}
