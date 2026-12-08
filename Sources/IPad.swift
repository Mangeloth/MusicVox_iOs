import UIKit
import AVKit

// MARK: - Versión «pro» para iPad: barra lateral + contenido + panel de reproducción

/// Renglón de la barra lateral.
/// Íconos de la barra lateral del iPad (dibujados, sin SF Symbols para iOS 12).
enum SidebarIcons {
    static func icon(_ item: SidebarView.Item) -> UIImage? {
        switch item {
        case .home: return Icons.home
        case .songs: return Icons.image { p in
            p.append(UIBezierPath(ovalIn: CGRect(x: 4, y: 14, width: 7, height: 6)))
            p.move(to: CGPoint(x: 11, y: 17)); p.addLine(to: CGPoint(x: 11, y: 4)); p.addLine(to: CGPoint(x: 19, y: 6.5)) }
        case .albums: return Icons.image { p in
            p.append(UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 18, height: 18)))
            p.append(UIBezierPath(ovalIn: CGRect(x: 10, y: 10, width: 4, height: 4))) }
        case .artists: return Icons.image { p in
            p.append(UIBezierPath(ovalIn: CGRect(x: 8, y: 3.5, width: 8, height: 8)))
            p.move(to: CGPoint(x: 4, y: 20.5)); p.addCurve(to: CGPoint(x: 20, y: 20.5), controlPoint1: CGPoint(x: 5, y: 13), controlPoint2: CGPoint(x: 19, y: 13)) }
        case .folders: return Icons.image { p in
            p.move(to: CGPoint(x: 3, y: 6)); p.addLine(to: CGPoint(x: 9.5, y: 6)); p.addLine(to: CGPoint(x: 11.5, y: 8.5)); p.addLine(to: CGPoint(x: 21, y: 8.5))
            p.addLine(to: CGPoint(x: 21, y: 19)); p.addLine(to: CGPoint(x: 3, y: 19)); p.close() }
        case .carousel: return Icons.image { p in
            p.append(UIBezierPath(roundedRect: CGRect(x: 8, y: 5, width: 8, height: 14), cornerRadius: 1))
            p.move(to: CGPoint(x: 5.5, y: 7)); p.addLine(to: CGPoint(x: 2.5, y: 8.5)); p.addLine(to: CGPoint(x: 2.5, y: 15.5)); p.addLine(to: CGPoint(x: 5.5, y: 17))
            p.move(to: CGPoint(x: 18.5, y: 7)); p.addLine(to: CGPoint(x: 21.5, y: 8.5)); p.addLine(to: CGPoint(x: 21.5, y: 15.5)); p.addLine(to: CGPoint(x: 18.5, y: 17)) }
        case .allLists: return Icons.image { p in
            for y in [6.0, 12.0, 18.0] as [CGFloat] {
                p.move(to: CGPoint(x: 4, y: y)); p.addLine(to: CGPoint(x: 4.5, y: y))
                p.move(to: CGPoint(x: 9, y: y)); p.addLine(to: CGPoint(x: 20, y: y))
            } }
        case .stats: return Icons.image { p in
            p.move(to: CGPoint(x: 5, y: 20)); p.addLine(to: CGPoint(x: 5, y: 13))
            p.move(to: CGPoint(x: 10, y: 20)); p.addLine(to: CGPoint(x: 10, y: 5))
            p.move(to: CGPoint(x: 15, y: 20)); p.addLine(to: CGPoint(x: 15, y: 10))
            p.move(to: CGPoint(x: 20, y: 20)); p.addLine(to: CGPoint(x: 20, y: 15)) }
        case .settings: return Icons.settings
        case .list, .manual: return nil
        }
    }
}

final class SidebarButton: UIControl {
    let mark = UIImageView()
    let label = UILabel()
    var selectedItem = false { didSet { refresh() } }
    private let color: UIColor?

    init(_ title: String, color: UIColor? = nil, small: Bool = false, icon: UIImage? = nil) {
        self.color = color
        super.init(frame: .zero)
        mark.image = icon
        mark.contentMode = .scaleAspectFit
        layer.cornerRadius = 9
        mark.layer.cornerRadius = 5
        mark.isUserInteractionEnabled = false
        label.text = title
        label.font = Fonts.body(small ? 13 : 14)
        label.isUserInteractionEnabled = false
        let row = UIStackView(arrangedSubviews: [mark, label])
        row.spacing = 10; row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            mark.widthAnchor.constraint(equalToConstant: 18), mark.heightAnchor.constraint(equalToConstant: 18),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 34)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Settings.changed, object: nil)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func refresh() {
        let theme = Theme.current
        backgroundColor = selectedItem ? theme.glass2 : .clear
        label.textColor = color == nil || selectedItem ? theme.fg : theme.fg2
        label.font = Fonts.body(label.font.pointSize, selectedItem ? .semibold : .regular)
        if let c = color {
            mark.backgroundColor = c; mark.layer.borderWidth = 0
        } else {
            mark.backgroundColor = .clear
            mark.layer.borderWidth = 0
            mark.tintColor = selectedItem ? theme.accentText : theme.fg2
        }
    }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
}

final class SidebarView: GlassView {
    enum Item: Equatable { case home, songs, albums, artists, folders, list(Int), manual(String), allLists, carousel, stats, settings }
    var onSelect: ((Item) -> Void)?
    var onSearch: (() -> Void)?
    private let logo = UILabel()
    private let searchButton = UIButton(type: .custom)
    private let column = UIStackView()
    private var buttons: [(SidebarButton, Item)] = []
    private var sections: [UILabel] = []
    private let listsStack = UIStackView()
    private(set) var current: Item = .albums

    init() {
        super.init(cornerRadius: 20)
        logo.text = "MusicVox"
        logo.font = Fonts.title(22)
        searchButton.setTitle("  ⌕  Buscar", for: .normal)
        searchButton.titleLabel?.font = Fonts.body(13)
        searchButton.contentHorizontalAlignment = .left
        searchButton.layer.cornerRadius = 10
        searchButton.heightAnchor.constraint(equalToConstant: 34).isActive = true
        searchButton.addAction { [weak self] in self?.onSearch?() }
        column.axis = .vertical; column.spacing = 2
        column.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = false
        scroll.addSubview(column)
        contentView.addSubview(scroll)

        column.addArrangedSubview(logo)
        column.setCustomSpacing(12, after: logo)
        column.addArrangedSubview(searchButton)
        column.setCustomSpacing(14, after: searchButton)
        column.addArrangedSubview(section("Biblioteca"))
        for (t, i) in [("Inicio", Item.home), ("Canciones", .songs), ("Álbumes", .albums), ("Artistas", .artists), ("Carpetas", .folders), ("Carrusel", .carousel)] {
            column.addArrangedSubview(button(t, i))
        }
        column.setCustomSpacing(14, after: column.arrangedSubviews.last!)
        column.addArrangedSubview(section("Listas"))
        listsStack.axis = .vertical; listsStack.spacing = 2
        column.addArrangedSubview(listsStack)
        column.setCustomSpacing(14, after: listsStack)
        column.addArrangedSubview(section("Más"))
        column.addArrangedSubview(button("Estadísticas", .stats))
        column.addArrangedSubview(button("Ajustes", .settings))

        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            column.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 12),
            column.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 18),
            column.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -14),
            column.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -24)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(reloadLists), name: PlaylistStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(themed), name: Settings.changed, object: nil)
        reloadLists()
        themed()
        select(.albums, notify: false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    private func section(_ t: String) -> UILabel {
        let l = UILabel()
        l.text = t.uppercased()
        l.font = Fonts.body(11, .semibold)
        sections.append(l)
        return l
    }

    private func button(_ t: String, _ item: Item, color: UIColor? = nil, small: Bool = false) -> SidebarButton {
        let b = SidebarButton(t, color: color, small: small, icon: color == nil ? SidebarIcons.icon(item) : nil)
        b.addAction { [weak self] in self?.select(item) }
        buttons.append((b, item))
        return b
    }

    @objc private func reloadLists() {
        buttons.removeAll { b in
            if case .list = b.1 { return true }
            if case .manual = b.1 { return true }
            if b.1 == .allLists { return true }
            return false
        }
        listsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let palette: [UIColor] = [UIColor(hex: 0xFF5AA0), UIColor(hex: 0x00E0C0), UIColor(hex: 0xFFD23F), UIColor(hex: 0x6B5BFF), UIColor(hex: 0xC8FF00), UIColor(hex: 0xFF7A1F)]
        let mine = PlaylistStore.shared.manual.prefix(6)
        for (i, p) in mine.enumerated() {
            listsStack.addArrangedSubview(button(p.name, .manual(p.id), color: palette[i % palette.count], small: true))
        }
        for (i, p) in PlaylistStore.shared.smart.prefix(max(8 - mine.count, 3)).enumerated() {
            listsStack.addArrangedSubview(button(p.name, .list(i), color: palette[(i + mine.count) % palette.count], small: true))
        }
        listsStack.addArrangedSubview(button("Todas las listas", .allLists, small: true))
        select(current, notify: false)
    }

    func select(_ item: Item, notify: Bool = true) {
        if item != .carousel { current = item }
        buttons.forEach { $0.0.selectedItem = $0.1 == current }
        if notify { onSelect?(item) }
    }

    @objc private func themed() {
        let theme = Theme.current
        logo.textColor = theme.fg
        sections.forEach { $0.textColor = theme.fg3 }
        searchButton.backgroundColor = theme.glass2
        searchButton.setTitleColor(theme.fg3, for: .normal)
    }
}

/// Panel derecho: lo que suena, controles y lo que sigue.
final class NowPlayingPanel: GlassView, UITableViewDataSource, UITableViewDelegate {
    private let art = ArtworkView(radius: 12)
    private let title = UILabel(), subtitle = UILabel()
    private let slider = UISlider()
    private let elapsed = UILabel(), remaining = UILabel()
    private let playButton = iconButton(Icons.play(28), size: 52)
    private let prevButton = iconButton(Icons.previous(22), size: 44)
    private let nextButton = iconButton(Icons.next(22), size: 44)
    private let shuffleButton = iconButton(Icons.shuffle, size: 40)
    private let repeatButton = iconButton(Icons.repeatAll, size: 40)
    private let upNext = UILabel()
    private let hideButton = UIButton(type: .system)
    private let table = UITableView(frame: .zero, style: .plain)
    private let empty = UILabel()
    private var scrubbing = false
    var onExpand: (() -> Void)?
    var onHide: (() -> Void)?

    init() {
        super.init(cornerRadius: 20)
        art.isUserInteractionEnabled = true
        art.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(expand)))
        title.font = Fonts.body(18, .bold); title.numberOfLines = 2
        subtitle.font = Fonts.body(13)
        elapsed.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        remaining.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        remaining.textAlignment = .right
        slider.minimumTrackTintColor = Theme.accent
        slider.addTarget(self, action: #selector(scrubStart), for: .touchDown)
        slider.addTarget(self, action: #selector(scrubEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        upNext.text = "A CONTINUACIÓN"
        upNext.font = Fonts.body(11, .semibold)
        hideButton.setTitle("Ocultar ›", for: .normal)
        hideButton.titleLabel?.font = Fonts.body(12, .semibold)
        hideButton.addAction { [weak self] in self?.onHide?() }
        let openButton = UIButton(type: .system)
        openButton.setTitle("Abrir", for: .normal)
        openButton.titleLabel?.font = Fonts.body(12, .semibold)
        openButton.addAction { [weak self] in self?.onExpand?() }
        self.openButton = openButton
        empty.text = "Elige algo para escuchar"
        empty.font = Fonts.body(14); empty.textAlignment = .center
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.rowHeight = 50
        table.dataSource = self; table.delegate = self
        table.register(TrackCell.self, forCellReuseIdentifier: TrackCell.id)

        let times = UIStackView(arrangedSubviews: [elapsed, remaining]); times.distribution = .fillEqually
        let controls = UIStackView(arrangedSubviews: [shuffleButton, prevButton, playButton, nextButton, repeatButton])
        controls.distribution = .equalSpacing; controls.alignment = .center
        let head = UIStackView(arrangedSubviews: [upNext, UIView(), openButton, hideButton]); head.spacing = 12; head.alignment = .center
        let col = UIStackView(arrangedSubviews: [art, title, subtitle, slider, times, controls, head])
        col.axis = .vertical; col.spacing = 4
        col.setCustomSpacing(12, after: art)
        col.setCustomSpacing(8, after: subtitle)
        col.setCustomSpacing(8, after: controls)
        col.translatesAutoresizingMaskIntoConstraints = false
        table.translatesAutoresizingMaskIntoConstraints = false
        empty.translatesAutoresizingMaskIntoConstraints = false
        for v in [col, table, empty] as [UIView] { contentView.addSubview(v) }
        NSLayoutConstraint.activate([
            col.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            col.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            col.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            art.heightAnchor.constraint(equalTo: art.widthAnchor),
            table.topAnchor.constraint(equalTo: col.bottomAnchor, constant: 4),
            table.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            table.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            table.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            empty.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
        playButton.addAction { PlayerEngine.shared.togglePlay() }
        prevButton.addAction { PlayerEngine.shared.previous() }
        nextButton.addAction { PlayerEngine.shared.next() }
        shuffleButton.addAction { PlayerEngine.shared.toggleShuffle() }
        repeatButton.addAction { PlayerEngine.shared.cycleRepeat() }
        NotificationCenter.default.addObserver(self, selector: #selector(reloadPanel), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(progress), name: PlayerEngine.progress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reloadPanel), name: Settings.changed, object: nil)
        reloadPanel()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    private var openButton: UIButton?

    @objc private func expand() { if PlayerEngine.shared.current != nil { onExpand?() } }

    @objc func reloadPanel() {
        let p = PlayerEngine.shared, theme = Theme.current
        let t = p.current
        for v in [art, title, subtitle, slider, elapsed, remaining, playButton, prevButton, nextButton, shuffleButton, repeatButton, upNext, table] as [UIView] { v.isHidden = t == nil }
        empty.isHidden = t != nil
        openButton?.isHidden = t == nil; hideButton.isHidden = false
        empty.textColor = theme.fg2
        title.textColor = theme.fg; subtitle.textColor = theme.fg2; upNext.textColor = theme.fg3
        elapsed.textColor = theme.fg3; remaining.textColor = theme.fg3
        slider.maximumTrackTintColor = theme.track; slider.thumbTintColor = theme.fg
        for b in [playButton, prevButton, nextButton] { b.tintColor = theme.fg }
        shuffleButton.tintColor = p.shuffle ? theme.accentText : theme.fg3
        repeatButton.tintColor = p.repeatMode == .off ? theme.fg3 : theme.accentText
        hideButton.tintColor = theme.accentText
        openButton?.tintColor = theme.accentText
        playButton.setImage(p.isPlaying ? Icons.pause(28) : Icons.play(28), for: .normal)
        if let t = t {
            title.text = t.title
            subtitle.text = "\(t.artist) — \(t.album)"
            art.load(t, size: 520, fallback: t.album)
        }
        table.reloadData()
        progress()
    }

    @objc private func progress() {
        guard !scrubbing else { return }
        let p = PlayerEngine.shared
        slider.maximumValue = Float(max(p.duration, 1))
        slider.value = Float(p.currentTime)
        elapsed.text = formatTime(p.currentTime)
        remaining.text = "-" + formatTime(max(p.duration - p.currentTime, 0))
    }
    @objc private func scrubStart() { scrubbing = true }
    @objc private func scrubEnd() { PlayerEngine.shared.seek(to: TimeInterval(slider.value)); scrubbing = false }

    private var upcoming: [Int] {
        let p = PlayerEngine.shared
        guard p.index + 1 < p.queue.count else { return [] }
        return Array((p.index + 1)..<min(p.queue.count, p.index + 41))
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { upcoming.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        c.configure(PlayerEngine.shared.queue[upcoming[indexPath.row]], showNumber: false, playing: false)
        return c
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        PlayerEngine.shared.jump(to: upcoming[indexPath.row])
    }
}

/// Pantalla principal en iPad.
final class IPadRootViewController: UIViewController {
    private let background = STGBackgroundView()
    private let sidebar = SidebarView()
    private let content = EmbeddedContentView()
    private let nav = GlassNavigationController()
    private let panel = NowPlayingPanel()
    private let mini = MiniPlayerView()
    private let panelButton = PillButton(title: "‹ Panel", height: 32)
    private let menuButton = UIButton(type: .system)
    private let dim = UIButton(type: .custom)
    private var panelHidden = UserDefaults.standard.bool(forKey: "ipadPanelHidden")
    private var sidebarOpen = false

    override var childForStatusBarStyle: UIViewController? { nav.topViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(background)
        content.clipsToBounds = true
        view.addSubview(content)
        addChild(nav)
        content.addSubview(nav.view)
        nav.didMove(toParent: self)
        view.addSubview(mini)
        view.addSubview(panelButton)
        panelButton.useFrames()
        view.addSubview(panel)
        dim.backgroundColor = UIColor(white: 0, alpha: 0.55)
        dim.alpha = 0
        dim.addAction { [weak self] in self?.setSidebar(open: false) }
        view.addSubview(dim)
        view.addSubview(sidebar)
        menuButton.setTitle("☰  MusicVox", for: .normal)
        menuButton.titleLabel?.font = Fonts.body(17, .bold)
        menuButton.addAction { [weak self] in self?.setSidebar(open: true) }
        view.addSubview(menuButton)

        sidebar.onSelect = { [weak self] in self?.show($0) }
        sidebar.onSearch = { [weak self] in self?.search() }
        panel.onExpand = { [weak self] in self?.openNowPlaying() }
        panel.onHide = { [weak self] in self?.setPanel(hidden: true) }
        panelButton.addAction { [weak self] in self?.setPanel(hidden: false) }
        mini.onOpen = { [weak self] in self?.openNowPlaying() }
        show(.albums)

        NotificationCenter.default.addObserver(self, selector: #selector(relayout), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(themed), name: Settings.changed, object: nil)
        themed()
        LibraryStore.shared.reload()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func themed() { menuButton.tintColor = Theme.current.fg; setNeedsStatusBarAppearanceUpdate() }

    /// Horizontal amplio: tres columnas. Vertical: barra lateral escondida y reproductor abajo.
    private var wide: Bool { view.bounds.width >= 900 }

    @objc private func relayout() { view.setNeedsLayout() }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds, safe = view.safeAreaInsets
        background.frame = b
        dim.frame = b
        let m: CGFloat = 12
        let top = max(safe.top, m), bottom = b.height - max(safe.bottom, m)
        let hasTrack = PlayerEngine.shared.current != nil
        let sideW: CGFloat = 236
        if wide {
            sidebar.frame = CGRect(x: safe.left + m, y: top, width: sideW, height: bottom - top)
            sidebar.alpha = 1; sidebar.isHidden = false
            menuButton.isHidden = true
            dim.isHidden = true
            sidebarOpen = false
        } else {
            sidebar.frame = CGRect(x: sidebarOpen ? safe.left + m : -sideW - 20, y: top, width: sideW, height: bottom - top)
            menuButton.isHidden = false
            dim.isHidden = false
            menuButton.frame = CGRect(x: safe.left + 20, y: top, width: 160, height: 40)
            menuButton.contentHorizontalAlignment = .left
        }
        let showPanel = wide && !panelHidden
        let panelW: CGFloat = 288
        panel.isHidden = !showPanel
        if showPanel { panel.frame = CGRect(x: b.width - safe.right - m - panelW, y: top, width: panelW, height: bottom - top) }
        let left = wide ? sidebar.frame.maxX + 8 : safe.left
        let right = showPanel ? panel.frame.minX - 8 : b.width - safe.right
        let showMini = hasTrack && !showPanel
        mini.isHidden = !showMini
        panelButton.isHidden = !(showMini && wide)
        if showMini {
            let pbW: CGFloat = wide ? 96 : 0
            mini.frame = CGRect(x: left + 10, y: bottom - 64, width: right - left - 20 - (pbW > 0 ? pbW + 10 : 0), height: 64)
            panelButton.frame = CGRect(x: mini.frame.maxX + 10, y: mini.frame.midY - 16, width: pbW, height: 32)
        }
        // Vertical: el contenido empieza debajo de «☰ MusicVox» para que «Atrás» no quede encima.
        let contentY: CGFloat = wide ? 0 : menuButton.frame.maxY + 2
        content.frame = CGRect(x: left, y: contentY, width: right - left, height: b.height - contentY)
        nav.view.frame = content.bounds
        menuButton.alpha = sidebarOpen ? 0 : 1
        var extra = UIEdgeInsets.zero
        if showMini { extra.bottom = 76 }
        if nav.additionalSafeAreaInsets != extra { nav.additionalSafeAreaInsets = extra }
    }

    private func setSidebar(open: Bool) {
        sidebarOpen = open
        UIView.animate(withDuration: 0.28) {
            self.dim.alpha = open ? 1 : 0
            self.view.setNeedsLayout(); self.view.layoutIfNeeded()
        }
    }

    private func setPanel(hidden: Bool) {
        panelHidden = hidden
        UserDefaults.standard.set(hidden, forKey: "ipadPanelHidden")
        UIView.animate(withDuration: 0.25) { self.view.setNeedsLayout(); self.view.layoutIfNeeded() }
    }

    private func show(_ item: SidebarView.Item) {
        if !wide && sidebarOpen { setSidebar(open: false) }
        let vc: UIViewController
        switch item {
        case .home: vc = HomeViewController()
        case .songs, .albums, .artists, .folders:
            let l = LibraryViewController()
            l.startMode = item == .songs ? 0 : item == .albums ? 1 : item == .artists ? 2 : 3
            vc = l
        case .list(let i):
            let lists = PlaylistStore.shared.smart
            guard lists.indices.contains(i) else { return }
            let p = lists[i]
            vc = TrackListViewController(title: p.name, subtitle: "Lista inteligente", tracks: p.tracks(from: LibraryStore.shared.tracks), numbered: false)
        case .manual(let id):
            guard PlaylistStore.shared.manual(id) != nil else { return }
            vc = ManualPlaylistViewController(id: id)
        case .allLists: vc = PlaylistsViewController()
        case .carousel:
            let c = CoverFlowViewController()
            c.showsClose = true
            c.modalPresentationStyle = .fullScreen
            c.modalTransitionStyle = .crossDissolve
            present(c, animated: true)
            return
        case .stats: vc = StatsViewController()
        case .settings: vc = SettingsViewController()
        }
        nav.setViewControllers([vc], animated: false)
        setNeedsStatusBarAppearanceUpdate()
    }

    private func search() {
        sidebar.select(.songs, notify: false)
        show(.songs)
        (nav.viewControllers.first as? LibraryViewController)?.focusSearch()
    }

    func openNowPlaying() {
        var top: UIViewController = self
        while let p = top.presentedViewController { top = p }
        let vc = IPadNowPlayingViewController()
        vc.modalPresentationStyle = .fullScreen
        top.present(vc, animated: true)
    }

    // Atajos con teclado Bluetooth.
    override var canBecomeFirstResponder: Bool { true }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); becomeFirstResponder() }
    override var keyCommands: [UIKeyCommand]? {
        [UIKeyCommand(input: " ", modifierFlags: [], action: #selector(keyPlay), discoverabilityTitle: "Reproducir / pausa"),
         UIKeyCommand(input: UIKeyCommand.inputRightArrow, modifierFlags: [], action: #selector(keyNext), discoverabilityTitle: "Siguiente"),
         UIKeyCommand(input: UIKeyCommand.inputLeftArrow, modifierFlags: [], action: #selector(keyPrev), discoverabilityTitle: "Anterior"),
         UIKeyCommand(input: "f", modifierFlags: .command, action: #selector(keySearch), discoverabilityTitle: "Buscar"),
         UIKeyCommand(input: "l", modifierFlags: .command, action: #selector(keyPlayer), discoverabilityTitle: "Reproduciendo")]
    }
    @objc private func keyPlay() { PlayerEngine.shared.togglePlay() }
    @objc private func keyNext() { PlayerEngine.shared.next() }
    @objc private func keyPrev() { PlayerEngine.shared.previous() }
    @objc private func keySearch() { search() }
    @objc private func keyPlayer() { if PlayerEngine.shared.current != nil { openNowPlaying() } }
}

/// Reproduciendo a pantalla completa en iPad: portada y controles a la izquierda; letra, cola o ecualizador a la derecha.
final class IPadNowPlayingViewController: UIViewController {
    private enum Tab: Int { case lyrics, queue, eq }
    private let background = STGBackgroundView()
    private let art = ArtworkView(radius: 16)
    private let source = UILabel(), titleLabel = UILabel(), artistLabel = UILabel()
    private let slider = UISlider()
    private let elapsed = UILabel(), remaining = UILabel()
    private let playButton = iconButton(Icons.play(40), size: 68)
    private let prevButton = iconButton(Icons.previous(32), size: 56)
    private let nextButton = iconButton(Icons.next(32), size: 56)
    private let shuffleButton = iconButton(Icons.shuffle, size: 44)
    private let repeatButton = iconButton(Icons.repeatAll, size: 44)
    private let repeatOne = UILabel()
    private let closeButton = iconButton(Icons.chevronDown, size: 44)
    private let left = UIStackView()
    private var tabs: [PillButton] = []
    private let routeHolder = UIView()
    private let routePicker = AVRoutePickerView()
    private let moreButton = PillButton(title: "⋯", height: 34)
    private let card = GlassView(cornerRadius: 20)
    private let cardContent = EmbeddedContentView()
    private let lyrics = LyricsView()
    private var child: UIViewController?
    private let eqCard = GlassView(cornerRadius: 20)
    private let eqGraph = EQGraphView()
    private let eqTitle = UILabel(), eqPreset = UILabel()
    private var currentTab: Tab = .lyrics
    private var scrubbing = false

    override var preferredStatusBarStyle: UIStatusBarStyle { Theme.current.statusBar }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(background)
        source.font = Fonts.body(12, .semibold)
        titleLabel.font = Fonts.title(28); titleLabel.numberOfLines = 2
        artistLabel.font = Fonts.body(16)
        elapsed.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        remaining.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        remaining.textAlignment = .right
        slider.minimumTrackTintColor = Theme.accent
        slider.addTarget(self, action: #selector(scrubStart), for: .touchDown)
        slider.addTarget(self, action: #selector(scrubEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        repeatOne.text = "1"; repeatOne.font = Fonts.body(9, .bold); repeatOne.textAlignment = .center
        repeatOne.translatesAutoresizingMaskIntoConstraints = false
        repeatButton.addSubview(repeatOne)
        NSLayoutConstraint.activate([repeatOne.centerXAnchor.constraint(equalTo: repeatButton.centerXAnchor), repeatOne.centerYAnchor.constraint(equalTo: repeatButton.centerYAnchor)])
        let times = UIStackView(arrangedSubviews: [elapsed, remaining]); times.distribution = .fillEqually
        let controls = UIStackView(arrangedSubviews: [shuffleButton, prevButton, playButton, nextButton, repeatButton])
        controls.distribution = .equalSpacing; controls.alignment = .center
        for v in [art, source, titleLabel, artistLabel, slider, times, controls] as [UIView] { left.addArrangedSubview(v) }
        left.axis = .vertical; left.spacing = 6
        left.setCustomSpacing(18, after: art)
        left.setCustomSpacing(14, after: artistLabel)
        left.setCustomSpacing(10, after: times)
        art.translatesAutoresizingMaskIntoConstraints = false
        art.heightAnchor.constraint(equalTo: art.widthAnchor).isActive = true
        view.addSubview(left)

        for (i, t) in ["Letra", "A continuación", "Ecualizador"].enumerated() {
            let b = PillButton(title: t, height: 34)
            b.addAction { [weak self] in self?.select(Tab(rawValue: i)!) }
            tabs.append(b)
            view.addSubview(b)
            b.useFrames()
        }
        routeHolder.layer.cornerRadius = 17
        routePicker.frame = CGRect(x: 8, y: 0, width: 34, height: 34)
        routeHolder.addSubview(routePicker)
        view.addSubview(routeHolder)
        moreButton.addAction { [weak self] in self?.showMore() }
        view.addSubview(moreButton)
        moreButton.useFrames()
        view.addSubview(card)
        cardContent.clipsToBounds = true
        card.contentView.addSubview(cardContent)
        cardContent.addSubview(lyrics)

        eqTitle.text = "Ecualizador"; eqTitle.font = Fonts.body(13, .semibold)
        eqPreset.font = Fonts.body(12, .semibold)
        eqGraph.onChange = { i, v in
            var g = AudioSettings.shared.presetID == "custom" ? AudioSettings.shared.customGains : AudioSettings.shared.currentGains
            g[i] = v
            AudioSettings.shared.customGains = g
            if AudioSettings.shared.presetID != "custom" { AudioSettings.shared.presetID = "custom" }
            AudioSettings.shared.eqOn = true
        }
        eqCard.contentView.addSubview(eqTitle)
        eqCard.contentView.addSubview(eqPreset)
        eqCard.contentView.addSubview(eqGraph)
        view.addSubview(eqCard)
        view.addSubview(closeButton)
        closeButton.useFrames()

        closeButton.addAction { [weak self] in self?.dismiss(animated: true) }
        playButton.addAction { PlayerEngine.shared.togglePlay() }
        prevButton.addAction { PlayerEngine.shared.previous() }
        nextButton.addAction { PlayerEngine.shared.next() }
        shuffleButton.addAction { PlayerEngine.shared.toggleShuffle() }
        repeatButton.addAction { PlayerEngine.shared.cycleRepeat() }
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(close))
        swipe.direction = .down
        left.addGestureRecognizer(swipe)

        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(progress), name: PlayerEngine.progress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Settings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(eqChanged), name: AudioSettings.changed, object: nil)
        select(.lyrics)
        eqChanged()
    }

    deinit { NotificationCenter.default.removeObserver(self) }
    @objc private func close() { dismiss(animated: true) }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds, s = view.safeAreaInsets
        background.frame = b
        closeButton.frame = CGRect(x: s.left + 16, y: max(s.top, 12), width: 44, height: 44)
        let landscape = b.width > b.height
        let top = max(s.top, 12) + 48, bottom = b.height - max(s.bottom, 20)
        // Columna izquierda
        let leftW = landscape ? min(420, b.width * 0.4) : min(340, b.width * 0.44)
        let leftX = s.left + (landscape ? 56 : 28)
        left.frame = CGRect(x: leftX, y: 0, width: leftW, height: 10)
        let fit = left.systemLayoutSizeFitting(CGSize(width: leftW, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        let h = min(fit.height, bottom - top)
        left.frame = CGRect(x: leftX, y: top + max((bottom - top - h) / 2, 0), width: leftW, height: h)
        // Columna derecha
        let rx = left.frame.maxX + (landscape ? 52 : 28), rw = b.width - s.right - 28 - rx
        // AirPlay y ⋯ van en la barra de arriba, a la altura del botón de cerrar: así nunca tapan las pestañas.
        moreButton.frame = CGRect(x: b.width - s.right - 28 - 44, y: closeButton.frame.midY - 17, width: 44, height: 34)
        routeHolder.frame = CGRect(x: moreButton.frame.minX - 58, y: moreButton.frame.minY, width: 50, height: 34)
        tabs[1].setTitle(rw < 400 ? "Cola" : "A continuación", for: .normal)
        let natural = tabs.reduce(CGFloat(0)) { $0 + $1.intrinsicContentSize.width } + CGFloat(tabs.count - 1) * 8
        var x = rx
        for t in tabs {
            let w = natural > rw ? (rw - CGFloat(tabs.count - 1) * 8) / CGFloat(tabs.count) : t.intrinsicContentSize.width
            t.frame = CGRect(x: x, y: top - 6, width: w, height: 34)
            x += w + 8
        }
        let eqH: CGFloat = 132
        eqCard.isHidden = currentTab == .eq
        let cardBottom = currentTab == .eq ? bottom : bottom - eqH - 14
        card.frame = CGRect(x: rx, y: top + 42, width: rw, height: cardBottom - top - 42)
        cardContent.frame = card.bounds
        lyrics.frame = cardContent.bounds.insetBy(dx: 12, dy: 12)
        child?.view.frame = cardContent.bounds
        eqCard.frame = CGRect(x: rx, y: bottom - eqH, width: rw, height: eqH)
        eqTitle.frame = CGRect(x: 18, y: 14, width: 200, height: 18)
        eqPreset.frame = CGRect(x: eqCard.bounds.width - 218, y: 14, width: 200, height: 18)
        eqPreset.textAlignment = .right
        eqGraph.frame = CGRect(x: 10, y: 34, width: eqCard.bounds.width - 20, height: eqH - 40)
    }

    private func select(_ t: Tab) {
        currentTab = t
        for (i, b) in tabs.enumerated() { b.isOn = i == t.rawValue }
        child?.willMove(toParent: nil); child?.view.removeFromSuperview(); child?.removeFromParent(); child = nil
        lyrics.isHidden = t != .lyrics
        switch t {
        case .lyrics: lyrics.show(PlayerEngine.shared.current)
        case .queue: embed(QueueViewController())
        case .eq: embed(AudioViewController())
        }
        refresh()
        view.setNeedsLayout()
    }

    private func embed(_ vc: UIViewController) {
        addChild(vc)
        cardContent.addSubview(vc.view)
        vc.view.frame = cardContent.bounds
        vc.didMove(toParent: self)
        child = vc
    }

    @objc private func eqChanged() {
        let a = AudioSettings.shared, theme = Theme.current
        eqGraph.gains = a.currentGains
        eqPreset.text = a.eqOn ? (EQPreset.all.first { $0.id == a.presetID }?.name ?? "") : "Apagado"
        eqPreset.textColor = theme.accentText
        eqTitle.textColor = theme.fg
        eqGraph.alpha = a.eqOn ? 1 : 0.5
    }

    @objc private func refresh() {
        let p = PlayerEngine.shared, theme = Theme.current
        setNeedsStatusBarAppearanceUpdate()
        titleLabel.textColor = theme.fg; artistLabel.textColor = theme.fg2; source.textColor = theme.accentText
        elapsed.textColor = theme.fg3; remaining.textColor = theme.fg3
        slider.maximumTrackTintColor = theme.track; slider.thumbTintColor = theme.fg
        for b in [playButton, prevButton, nextButton, closeButton] { b.tintColor = theme.fg }
        shuffleButton.tintColor = p.shuffle ? theme.accentText : theme.fg3
        repeatButton.tintColor = p.repeatMode == .off ? theme.fg3 : theme.accentText
        repeatOne.isHidden = p.repeatMode != .one
        repeatOne.textColor = theme.accentText
        routeHolder.backgroundColor = theme.glass2
        routePicker.tintColor = theme.fg
        routePicker.activeTintColor = theme.accentText
        playButton.setImage(p.isPlaying ? Icons.pause(40) : Icons.play(40), for: .normal)
        lyrics.applyTheme()
        eqChanged()
        guard let t = p.current else { titleLabel.text = "Nada en reproducción"; artistLabel.text = nil; source.text = nil; return }
        titleLabel.text = t.title
        artistLabel.text = "\(t.artist) — \(t.album)"
        let origin = t.isCloud ? (t.cloudFile.flatMap { CloudStore.shared.account($0.account)?.kind.title.uppercased() } ?? "NUBE") + (t.isRemote ? " · EN LA NUBE" : "") : t.isSynced ? (t.playableURL == nil ? "ITUNES · PROTEGIDA" : "ITUNES") : "ARCHIVO"
        source.text = "\(p.index + 1) DE \(p.queue.count) · \(origin)"
        art.load(t, size: 840, fallback: t.album)
        if currentTab == .lyrics { lyrics.show(t) }
        progress()
        view.setNeedsLayout()
    }

    @objc private func progress() {
        guard !scrubbing else { return }
        let p = PlayerEngine.shared
        slider.maximumValue = Float(max(p.duration, 1))
        slider.value = Float(p.currentTime)
        if currentTab == .lyrics { lyrics.update(time: p.currentTime) }
        elapsed.text = formatTime(p.currentTime)
        remaining.text = "-" + formatTime(max(p.duration - p.currentTime, 0))
    }
    @objc private func scrubStart() { scrubbing = true }
    @objc private func scrubEnd() { PlayerEngine.shared.seek(to: TimeInterval(slider.value)); scrubbing = false }

    private func showMore() {
        guard let t = PlayerEngine.shared.current else { return }
        let a = UIAlertController(title: t.title, message: "\(t.artist) — \(t.album)", preferredStyle: .actionSheet)
        let albumTracks = LibraryStore.shared.albums.first { $0.tracks.contains { $0.id == t.id } }?.tracks ?? [t]
        a.addAction(UIAlertAction(title: "Datos y carátula del álbum", style: .default) { [weak self] _ in
            let vc = AlbumMetadataViewController(tracks: albumTracks)
            let nav = GlassNavigationController(rootViewController: vc)
            vc.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self?.dismissPresented))
            nav.modalPresentationStyle = .formSheet
            self?.present(nav, animated: true)
        })
        a.addAction(UIAlertAction(title: "Tocar el álbum completo", style: .default) { _ in
            if let i = albumTracks.firstIndex(where: { $0.id == t.id }) { PlayerEngine.shared.play(albumTracks, startAt: i) }
        })
        a.addAction(UIAlertAction(title: "Buscar la letra otra vez", style: .default) { [weak self] _ in
            LyricsStore.shared.remove(t)
            self?.lyrics.show(nil)
            self?.select(.lyrics)
        })
        a.popoverPresentationController?.sourceView = moreButton
        a.popoverPresentationController?.sourceRect = moreButton.bounds
        present(a, animated: true)
    }
    @objc private func dismissPresented() { presentedViewController?.dismiss(animated: true) }
}
