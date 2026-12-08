import UIKit
import AVKit

/// Distribución tipo iPod clásico: la portada del centro de frente y las demás giradas en perspectiva.
final class CoverFlowLayout: UICollectionViewFlowLayout {
    /// iPad: portadas más grandes y más álbumes visibles a los lados.
    var pro = false
    override init() {
        super.init()
        scrollDirection = .horizontal
        minimumLineSpacing = 0
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func prepare() {
        super.prepare()
        guard let cv = collectionView, cv.bounds.width > 0, cv.bounds.height > 0 else { return }
        let w = cv.bounds.width, h = cv.bounds.height
        let portrait = h > w
        let side: CGFloat
        if pro { side = portrait ? min(h * 0.5, w * 0.46) : min(h * 0.66, w * 0.34) }
        else { side = min(h * 0.62, w * 0.42) }
        itemSize = CGSize(width: side * (pro ? 0.36 : 0.55), height: side)
        let inset = (w - itemSize.width) / 2
        // Una sola fila siempre: el espacio sobrante va arriba y abajo (con lugar para el reflejo).
        minimumInteritemSpacing = h
        if pro {
            let top = max(floor((h - side * 1.3) / 2), 0)
            let bottom = max(h - side - top - 1, 0)
            sectionInset = UIEdgeInsets(top: top, left: inset, bottom: bottom, right: inset)
        } else {
            sectionInset = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
        }
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool { true }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard let cv = collectionView, let attrs = super.layoutAttributesForElements(in: rect.insetBy(dx: -cv.bounds.width, dy: 0)) else { return nil }
        let center = cv.contentOffset.x + cv.bounds.width / 2
        let side = itemSize.height
        return attrs.compactMap { a in
            guard let c = a.copy() as? UICollectionViewLayoutAttributes else { return nil }
            let d = (c.center.x - center) / itemSize.width          // en "pasos" de portada
            let clamped = max(-1, min(1, d))
            var t = CATransform3DIdentity
            t.m34 = -1 / 900
            // Las laterales se apilan cerca del centro y giran 65°.
            t = CATransform3DTranslate(t, clamped * side * 0.28, 0, -abs(clamped) * side * 0.35)
            t = CATransform3DRotate(t, -clamped * .pi * 0.36, 0, 1, 0)
            c.size = CGSize(width: side, height: side)
            c.transform3D = t
            c.zIndex = 1000 - Int(abs(d) * 10)
            c.alpha = abs(d) > 6 ? 0 : 1
            return c
        }
    }

    override func targetContentOffset(forProposedContentOffset proposed: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
        guard let cv = collectionView else { return proposed }
        let step = itemSize.width
        let page = (proposed.x / step).rounded()
        let maxPage = CGFloat(max(cv.numberOfItems(inSection: 0) - 1, 0))
        return CGPoint(x: min(max(page, 0), maxPage) * step, y: proposed.y)
    }
}

final class CoverCell: UICollectionViewCell {
    let art = UIImageView()
    let reflection = UIImageView()
    private var token: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        art.contentMode = .scaleAspectFill
        art.clipsToBounds = true
        art.layer.cornerRadius = 4
        reflection.contentMode = .scaleAspectFill
        reflection.clipsToBounds = true
        reflection.transform = CGAffineTransform(scaleX: 1, y: -1)
        reflection.alpha = 0.25
        let mask = CAGradientLayer()
        mask.colors = [UIColor.clear.cgColor, UIColor.black.cgColor]
        mask.locations = [0.55, 1]
        reflection.layer.mask = mask
        contentView.addSubview(reflection)
        contentView.addSubview(art)
        layer.allowsEdgeAntialiasing = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func layoutSubviews() {
        super.layoutSubviews()
        art.frame = contentView.bounds
        reflection.frame = contentView.bounds.offsetBy(dx: 0, dy: contentView.bounds.height + 2)
        reflection.layer.mask?.frame = reflection.bounds
    }

    func configure(_ a: Album, side: CGFloat) {
        let ph = ArtworkCache.placeholder(a.title, size: side)
        art.image = ph; reflection.image = ph
        guard let t = a.representative else { return }
        token = t.id
        ArtworkCache.shared.image(for: t, size: side) { [weak self] img in
            guard let self = self, self.token == t.id, let img = img else { return }
            self.art.image = img; self.reflection.image = img
        }
    }
}


extension Icons {
    /// Flecha circular para «voltear de regreso».
    static var flipBack: UIImage { image { p in
        p.addArc(withCenter: CGPoint(x: 12, y: 12), radius: 7.5, startAngle: -.pi * 0.2, endAngle: .pi * 1.45, clockwise: true)
        p.move(to: CGPoint(x: 18.2, y: 4.6)); p.addLine(to: CGPoint(x: 18.3, y: 8.6)); p.addLine(to: CGPoint(x: 14.3, y: 8.4))
    } }
}

/// Celda del reverso del álbum: número, título y duración.
final class FlipTrackCell: UITableViewCell {
    let number = UILabel(), title = UILabel(), time = UILabel()
    private let pill = UIView()
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        pill.layer.cornerRadius = 7
        pill.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(pill)
        number.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        number.textAlignment = .right
        number.widthAnchor.constraint(equalToConstant: 20).isActive = true
        title.font = Fonts.body(14)
        time.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        time.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [number, title, time])
        row.spacing = 10; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            pill.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            pill.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            pill.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 1),
            pill.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -1),
            row.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -10),
            row.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func configure(_ t: Track, n: Int, playing: Bool) {
        let theme = Theme.current
        number.text = "\(n)"
        title.text = t.title
        time.text = formatTime(t.duration)
        pill.backgroundColor = playing ? Theme.accent : .clear
        let dark = UIColor(hex: 0x0B0B0D)
        title.textColor = playing ? dark : theme.fg
        title.font = Fonts.body(14, playing ? .semibold : .regular)
        number.textColor = playing ? dark : theme.fg3
        time.textColor = playing ? dark : theme.fg3
    }
}

/// Reverso de la portada: encabezado del álbum y su lista de canciones.
final class AlbumBackPanel: GlassView, UITableViewDataSource, UITableViewDelegate {
    private let art = UIImageView()
    private let title = UILabel(), subtitle = UILabel()
    let flipButton = iconButton(Icons.flipBack, size: 36)
    private let table = UITableView(frame: .zero, style: .plain)
    private let divider = UIView()
    private var tracks: [Track] = []
    var onPick: ((Int) -> Void)?

    init() {
        super.init(cornerRadius: 14)
        art.layer.cornerRadius = 5; art.clipsToBounds = true; art.contentMode = .scaleAspectFill
        art.widthAnchor.constraint(equalToConstant: 40).isActive = true
        art.heightAnchor.constraint(equalToConstant: 40).isActive = true
        title.font = Fonts.body(15, .bold)
        subtitle.font = Fonts.body(11)
        let texts = UIStackView(arrangedSubviews: [title, subtitle])
        texts.axis = .vertical; texts.spacing = 1
        let header = UIStackView(arrangedSubviews: [art, texts, flipButton])
        header.spacing = 10; header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false
        divider.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.rowHeight = 30
        table.dataSource = self; table.delegate = self
        table.register(FlipTrackCell.self, forCellReuseIdentifier: "f")
        table.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 4, right: 0)
        table.translatesAutoresizingMaskIntoConstraints = false
        for v in [header, divider, table] { contentView.addSubview(v) }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            header.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            divider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            divider.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            divider.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            table.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            table.topAnchor.constraint(equalTo: divider.bottomAnchor),
            table.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PlayerEngine.changed, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func show(_ album: Album, image: UIImage?) {
        tracks = album.tracks
        art.image = image
        title.text = album.title
        let year = album.tracks.map { $0.year }.first { $0 > 0 }
        let n = tracks.count
        subtitle.text = [album.artist, year.map { "\($0)" }, "\(n) \(n == 1 ? "canción" : "canciones")"].compactMap { $0 }.joined(separator: " · ")
        let theme = Theme.current
        title.textColor = theme.fg; subtitle.textColor = theme.fg2
        flipButton.tintColor = theme.fg2
        divider.backgroundColor = theme.line
        table.reloadData()
        if let cur = PlayerEngine.shared.current, let i = tracks.firstIndex(where: { $0.id == cur.id }) {
            table.layoutIfNeeded()
            table.scrollToRow(at: IndexPath(row: i, section: 0), at: .middle, animated: false)
        } else if !tracks.isEmpty {
            table.setContentOffset(CGPoint(x: 0, y: -table.contentInset.top), animated: false)
        }
    }

    @objc private func reload() { table.reloadData() }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { tracks.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = tableView.dequeueReusableCell(withIdentifier: "f", for: indexPath) as! FlipTrackCell
        let t = tracks[indexPath.row]
        c.configure(t, n: t.trackNumber > 0 ? t.trackNumber : indexPath.row + 1, playing: PlayerEngine.shared.current?.id == t.id)
        return c
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) { onPick?(indexPath.row) }
}

/// Reproductor horizontal estilo iPod: portada inclinada con reflejo a la izquierda y controles a la derecha.
final class LandscapePlayerView: UIView {
    private let artHolder = UIView()
    private let art = UIImageView(), reflection = UIImageView()
    private let lyrics = LyricsView()
    private var showingLyrics = false
    private let position = UILabel(), title = UILabel(), artist = UILabel()
    private let slider = UISlider()
    private let elapsed = UILabel(), remaining = UILabel()
    private let playButton = iconButton(Icons.play(36), size: 64)
    private let prevButton = iconButton(Icons.previous(28), size: 52)
    private let nextButton = iconButton(Icons.next(28), size: 52)
    private let shuffleButton = iconButton(Icons.shuffle, size: 44)
    private let repeatButton = iconButton(Icons.repeatAll, size: 44)
    private let repeatOne = UILabel()
    private let lyricsPill = PillButton(title: "Letra")
    private let queuePill = PillButton(title: "Cola")
    private let backPill = PillButton(title: "‹ Carrusel")
    private let routePicker = AVRoutePickerView()
    private let routeHolder = UIView()
    private var scrubbing = false
    private var artToken: String?
    var onBack: (() -> Void)?
    var onQueue: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        art.contentMode = .scaleAspectFill; art.clipsToBounds = true; art.layer.cornerRadius = 6
        reflection.contentMode = .scaleAspectFill; reflection.clipsToBounds = true
        reflection.transform = CGAffineTransform(scaleX: 1, y: -1)
        reflection.alpha = 0.25
        let mask = CAGradientLayer()
        mask.colors = [UIColor.clear.cgColor, UIColor.black.cgColor]
        mask.locations = [0.6, 1]
        reflection.layer.mask = mask
        artHolder.addSubview(reflection); artHolder.addSubview(art)
        addSubview(artHolder)
        lyrics.alpha = 0; lyrics.isHidden = true
        addSubview(lyrics)

        position.font = Fonts.body(12, .semibold)
        title.font = Fonts.title(28); title.numberOfLines = 2; title.adjustsFontSizeToFitWidth = true; title.minimumScaleFactor = 0.6
        artist.font = Fonts.body(17)
        elapsed.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        remaining.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        remaining.textAlignment = .right
        slider.minimumTrackTintColor = Theme.accent
        slider.addTarget(self, action: #selector(scrubStart), for: .touchDown)
        slider.addTarget(self, action: #selector(scrubEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        slider.addTarget(self, action: #selector(scrubMove), for: .valueChanged)
        repeatOne.text = "1"; repeatOne.font = Fonts.body(9, .bold); repeatOne.textAlignment = .center
        repeatOne.translatesAutoresizingMaskIntoConstraints = false
        repeatButton.addSubview(repeatOne)

        let times = UIStackView(arrangedSubviews: [elapsed, remaining]); times.distribution = .fillEqually
        let controls = UIStackView(arrangedSubviews: [shuffleButton, prevButton, playButton, nextButton, repeatButton])
        controls.distribution = .equalSpacing; controls.alignment = .center
        // AirPlay dentro de una píldora del mismo estilo.
        routeHolder.layer.cornerRadius = 18
        routeHolder.translatesAutoresizingMaskIntoConstraints = false
        routePicker.translatesAutoresizingMaskIntoConstraints = false
        routeHolder.addSubview(routePicker)
        NSLayoutConstraint.activate([
            routeHolder.widthAnchor.constraint(equalToConstant: 52), routeHolder.heightAnchor.constraint(equalToConstant: 36),
            routePicker.centerXAnchor.constraint(equalTo: routeHolder.centerXAnchor), routePicker.centerYAnchor.constraint(equalTo: routeHolder.centerYAnchor),
            routePicker.widthAnchor.constraint(equalToConstant: 36), routePicker.heightAnchor.constraint(equalToConstant: 36)
        ])
        let pills = UIStackView(arrangedSubviews: [lyricsPill, queuePill, routeHolder, backPill, UIView()])
        pills.spacing = 10; pills.alignment = .center
        let column = UIStackView(arrangedSubviews: [position, title, artist, slider, times, controls, pills])
        column.axis = .vertical; column.spacing = 6
        column.setCustomSpacing(18, after: artist)
        column.setCustomSpacing(2, after: slider)
        column.setCustomSpacing(10, after: times)
        column.setCustomSpacing(14, after: controls)
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        let g = safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: centerXAnchor, constant: -40),
            column.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -28),
            column.centerYAnchor.constraint(equalTo: g.centerYAnchor),
            column.topAnchor.constraint(greaterThanOrEqualTo: g.topAnchor, constant: 8),
            repeatOne.centerXAnchor.constraint(equalTo: repeatButton.centerXAnchor),
            repeatOne.centerYAnchor.constraint(equalTo: repeatButton.centerYAnchor)
        ])

        playButton.addAction { PlayerEngine.shared.togglePlay() }
        prevButton.addAction { PlayerEngine.shared.previous() }
        nextButton.addAction { PlayerEngine.shared.next() }
        shuffleButton.addAction { PlayerEngine.shared.toggleShuffle() }
        repeatButton.addAction { PlayerEngine.shared.cycleRepeat() }
        lyricsPill.addAction { [weak self] in self?.toggleLyrics() }
        queuePill.addAction { [weak self] in self?.onQueue?() }
        backPill.addAction { [weak self] in self?.onBack?() }
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swipedBack))
        swipe.direction = .right
        addGestureRecognizer(swipe)

        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(progress), name: PlayerEngine.progress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Settings.changed, object: nil)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func swipedBack() { onBack?() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let g = safeAreaLayoutGuide.layoutFrame
        let side = min(g.height * 0.66, bounds.width * 0.34)
        let cx = g.minX + (bounds.midX - 40 - g.minX) / 2
        let top = g.minY + max((g.height - side * 1.22) / 2, 6)
        artHolder.layer.transform = CATransform3DIdentity
        artHolder.frame = CGRect(x: cx - side / 2, y: top, width: side, height: side * 1.3)
        art.frame = CGRect(x: 0, y: 0, width: side, height: side)
        reflection.frame = CGRect(x: 0, y: side + 3, width: side, height: side)
        reflection.layer.mask?.frame = reflection.bounds
        var t = CATransform3DIdentity
        t.m34 = -1 / 900
        artHolder.layer.transform = CATransform3DRotate(t, .pi * 0.08, 0, 1, 0)
        lyrics.frame = CGRect(x: g.minX + 12, y: g.minY + 6, width: bounds.midX - 52 - g.minX - 12, height: g.height - 12)
    }

    private func toggleLyrics() {
        showingLyrics.toggle()
        if showingLyrics { lyrics.show(PlayerEngine.shared.current) }
        lyrics.isHidden = false
        UIView.animate(withDuration: 0.25, animations: {
            self.lyrics.alpha = self.showingLyrics ? 1 : 0
            self.artHolder.alpha = self.showingLyrics ? 0 : 1
        }) { _ in self.lyrics.isHidden = !self.showingLyrics }
        refresh()
    }

    @objc func refresh() {
        let p = PlayerEngine.shared, theme = Theme.current
        title.textColor = theme.fg; artist.textColor = theme.fg2; position.textColor = theme.fg3
        elapsed.textColor = theme.fg2; remaining.textColor = theme.fg2
        slider.maximumTrackTintColor = theme.track
        slider.thumbTintColor = theme.fg
        for b in [playButton, prevButton, nextButton] { b.tintColor = theme.fg }
        playButton.setImage(p.isPlaying ? Icons.pause(36) : Icons.play(36), for: .normal)
        shuffleButton.tintColor = p.shuffle ? theme.accentText : theme.fg3
        repeatButton.tintColor = p.repeatMode == .off ? theme.fg3 : theme.accentText
        repeatOne.isHidden = p.repeatMode != .one
        repeatOne.textColor = theme.accentText
        lyricsPill.isOn = showingLyrics
        routeHolder.backgroundColor = theme.glass2
        routePicker.tintColor = theme.fg
        routePicker.activeTintColor = theme.accentText
        lyrics.applyTheme()
        guard let t = p.current else {
            title.text = "Nada en reproducción"; artist.text = nil; position.text = nil
            art.image = nil; reflection.image = nil; return
        }
        title.text = t.title
        artist.text = t.artist
        position.text = "\(p.index + 1) de \(p.queue.count) · \(t.album)"
        if artToken != t.id {
            artToken = t.id
            let ph = ArtworkCache.placeholder(t.album, size: 400)
            art.image = ph; reflection.image = ph
            ArtworkCache.shared.image(for: t, size: 600) { [weak self] img in
                guard let self = self, self.artToken == t.id, let img = img else { return }
                self.art.image = img; self.reflection.image = img
            }
        }
        if showingLyrics { lyrics.show(t) }
        progress()
    }

    @objc private func progress() {
        guard !scrubbing else { return }
        let p = PlayerEngine.shared
        slider.maximumValue = Float(max(p.duration, 1))
        slider.value = Float(p.currentTime)
        if showingLyrics { lyrics.update(time: p.currentTime) }
        elapsed.text = formatTime(p.currentTime)
        remaining.text = "-" + formatTime(max(p.duration - p.currentTime, 0))
    }
    @objc private func scrubStart() { scrubbing = true }
    @objc private func scrubMove() {
        elapsed.text = formatTime(TimeInterval(slider.value))
        remaining.text = "-" + formatTime(max(PlayerEngine.shared.duration - TimeInterval(slider.value), 0))
    }
    @objc private func scrubEnd() {
        PlayerEngine.shared.seek(to: TimeInterval(slider.value))
        scrubbing = false
    }
}

/// Carrusel de portadas a pantalla completa (horizontal), como el iPod clásico:
/// tocar la del centro la voltea y muestra sus canciones; al elegir una aparece el reproductor horizontal.
final class CoverFlowViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private let background = STGBackgroundView()
    private let layout = CoverFlowLayout()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let titleLabel = UILabel()
    private let artistLabel = UILabel()
    private let info = UIStackView()
    private let closeButton = iconButton(Icons.chevronDown, size: 44)
    private let nowPill = PillButton(title: "Reproduciendo ›", height: 34)
    private var albums: [Album] = []
    private var centered = -1
    var showsClose = false

    // Volteo
    private let dim = UIButton(type: .custom)
    private let flipContainer = UIView()
    private let front = UIImageView()
    private let back = AlbumBackPanel()
    private let book = AlbumBookPanel()
    private var backView: UIView { pro ? book : back }
    private var flippedIndex: Int?
    private let pro = UIDevice.current.userInterfaceIdiom == .pad
    // iPad: filtros, barra A–Z y mini reproductor
    private enum Kind: Int { case albums, artists, lists, recent }
    private var kind: Kind = .albums
    private var filterPills: [PillButton] = []
    private let filters = UIStackView()
    private let scrubber = AZScrubber()
    private let mini = MiniPlayerView()
    private var animating = false
    private var collectionTop: NSLayoutConstraint?
    private var miniTopRow: NSLayoutConstraint?
    private var miniSecondRow: NSLayoutConstraint?

    // Reproductor horizontal
    private let player = LandscapePlayerView()
    private(set) var isShowingPlayer = false

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        layout.pro = pro
        if pro { showsClose = true }
        loadItems()
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.showsHorizontalScrollIndicator = false
        collection.decelerationRate = .fast
        collection.register(CoverCell.self, forCellWithReuseIdentifier: "c")
        collection.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collection)
        titleLabel.font = Fonts.body(20, .bold)
        titleLabel.textAlignment = .center
        artistLabel.font = Fonts.body(15)
        artistLabel.textAlignment = .center
        info.addArrangedSubview(titleLabel); info.addArrangedSubview(artistLabel)
        info.axis = .vertical; info.spacing = 2
        info.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(info)

        dim.backgroundColor = UIColor(white: 0, alpha: 0.25)
        dim.alpha = 0
        dim.addAction { [weak self] in self?.closeAlbum() }
        view.addSubview(dim)
        front.contentMode = .scaleAspectFill
        front.clipsToBounds = true
        front.layer.cornerRadius = 4
        back.isHidden = true
        back.layer.shadowOpacity = 0
        back.flipButton.addAction { [weak self] in self?.closeAlbum() }
        back.onPick = { [weak self] i in self?.pick(i) }
        book.isHidden = true
        book.onClose = { [weak self] in self?.closeAlbum() }
        book.onPick = { [weak self] i in self?.pick(i) }
        book.onPlay = { [weak self] shuffled in
            guard let self = self, let i = self.flippedIndex else { return }
            let t = self.albums[i].tracks
            guard !t.isEmpty else { return }
            PlayerEngine.shared.play(t, startAt: shuffled ? Int.random(in: 0..<t.count) : 0, shuffled: shuffled)
            self.closeAlbum { self.openProPlayer() }
        }
        book.onEdit = { [weak self] in
            guard let self = self, let i = self.flippedIndex else { return }
            let vc = AlbumMetadataViewController(tracks: self.albums[i].tracks)
            let nav = GlassNavigationController(rootViewController: vc)
            vc.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.dismissPresented))
            nav.modalPresentationStyle = .formSheet
            self.present(nav, animated: true)
        }
        flipContainer.addSubview(front)
        flipContainer.addSubview(back)
        flipContainer.addSubview(book)
        flipContainer.isHidden = true
        view.addSubview(flipContainer)

        player.alpha = 0
        player.isHidden = true
        player.translatesAutoresizingMaskIntoConstraints = false
        player.onBack = { [weak self] in self?.hidePlayer() }
        player.onQueue = { [weak self] in
            let nav = GlassNavigationController(rootViewController: QueueViewController())
            nav.modalPresentationStyle = .fullScreen
            self?.present(nav, animated: true)
        }
        view.addSubview(player)

        closeButton.isHidden = !showsClose
        closeButton.addAction { [weak self] in self?.dismiss(animated: true) }
        view.addSubview(closeButton)
        nowPill.addAction { [weak self] in self?.showPlayer() }
        view.addSubview(nowPill)
        let g = view.safeAreaLayoutGuide
        collectionTop = collection.topAnchor.constraint(equalTo: g.topAnchor, constant: pro ? 80 : 8)
        collectionTop?.isActive = true
        if pro { setupPro() }
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor), background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.topAnchor.constraint(equalTo: view.topAnchor), background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            player.leadingAnchor.constraint(equalTo: view.leadingAnchor), player.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            player.topAnchor.constraint(equalTo: view.topAnchor), player.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            collection.leadingAnchor.constraint(equalTo: view.leadingAnchor), collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collection.bottomAnchor.constraint(equalTo: info.topAnchor, constant: -4),
            info.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            info.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            info.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: pro ? -86 : -10),
            closeButton.topAnchor.constraint(equalTo: g.topAnchor, constant: 4),
            closeButton.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 8),
            nowPill.topAnchor.constraint(equalTo: g.topAnchor, constant: 10),
            nowPill.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -14)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged), name: Settings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged), name: PlayerEngine.changed, object: nil)
        themeChanged()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        dim.frame = view.bounds
        if pro { placeMini() }
        if flippedIndex != nil, !animating { flipContainer.frame = panelFrame(); layoutFlip() }
    }

    private var didInitialScroll = false
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Empieza en el álbum que está sonando, si lo hay.
        if !didInitialScroll, let cur = PlayerEngine.shared.current, let i = albums.firstIndex(where: { $0.tracks.contains { $0.id == cur.id } }) {
            collection.setContentOffset(CGPoint(x: CGFloat(i) * layout.itemSize.width, y: 0), animated: false)
        }
        didInitialScroll = true
        updateCentered()
    }

    @objc private func themeChanged() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        artistLabel.textColor = theme.fg2
        closeButton.tintColor = theme.fg
        nowPill.isHidden = pro || PlayerEngine.shared.current == nil || isShowingPlayer || flippedIndex != nil
        if pro {
            mini.isHidden = PlayerEngine.shared.current == nil
            titleLabel.font = Fonts.title(26)
            view.setNeedsLayout()
        }
    }

    // MARK: iPad (carrusel pro)

    private func loadItems() {
        let lib = LibraryStore.shared
        switch kind {
        case .albums:
            albums = lib.albums.sorted { ($0.artist.lowercased(), $0.title.lowercased()) < ($1.artist.lowercased(), $1.title.lowercased()) }
        case .artists:
            albums = lib.artists.sorted { $0.name.lowercased() < $1.name.lowercased() }.map { a in
                let al = Album(key: "artist:" + a.name, title: a.name, artist: "\(a.tracks.count) \(a.tracks.count == 1 ? "canción" : "canciones")")
                al.tracks = a.tracks
                return al
            }
        case .lists:
            let mine = PlaylistStore.shared.manual.map { p -> Album in
                let t = p.tracks
                let al = Album(key: "mylist:" + p.id, title: p.name, artist: "Mi lista · \(t.count) canciones")
                al.tracks = t
                return al
            }
            albums = (mine + PlaylistStore.shared.smart.map { p in
                let t = p.tracks(from: lib.tracks)
                let al = Album(key: "list:" + p.name, title: p.name, artist: "Lista · \(t.count) canciones")
                al.tracks = t
                return al
            }).filter { !$0.tracks.isEmpty }
        case .recent:
            let newest: (Album) -> Date = { $0.tracks.map { $0.dateAdded }.max() ?? .distantPast }
            albums = Array(lib.albums.sorted { newest($0) > newest($1) }.prefix(150))
        }
    }

    /// Letra con la que se ordena cada portada (artista en álbumes, nombre en lo demás).
    private func sortLetter(_ a: Album) -> String {
        let text = kind == .albums ? a.artist : a.title
        let f = String(text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).prefix(1)).uppercased()
        return f.rangeOfCharacter(from: .letters) == nil ? "#" : f
    }

    private func setupPro() {
        for (i, t) in ["Álbumes", "Artistas", "Listas", "Recientes"].enumerated() {
            let b = PillButton(title: t, height: 34)
            b.isOn = i == 0
            b.addAction { [weak self] in self?.setKind(Kind(rawValue: i)!) }
            filterPills.append(b)
            filters.addArrangedSubview(b)
        }
        filters.spacing = 8
        filters.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(filters, belowSubview: dim)
        scrubber.translatesAutoresizingMaskIntoConstraints = false
        scrubber.onLetter = { [weak self] l in self?.jump(to: l) }
        view.insertSubview(scrubber, belowSubview: dim)
        mini.translatesAutoresizingMaskIntoConstraints = false
        mini.onOpen = { [weak self] in self?.openProPlayer() }
        view.insertSubview(mini, belowSubview: dim)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            filters.leadingAnchor.constraint(equalTo: closeButton.trailingAnchor, constant: 14),
            filters.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            mini.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -18),
            mini.widthAnchor.constraint(equalToConstant: 320),
            mini.heightAnchor.constraint(equalToConstant: 56),
            scrubber.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 70),
            scrubber.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -70),
            scrubber.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -16),
            scrubber.heightAnchor.constraint(equalToConstant: 52)
        ])
        miniTopRow = mini.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor)
        miniSecondRow = mini.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 12)
        miniTopRow?.isActive = true
        closeButton.setImage(Icons.image { p in
            p.move(to: CGPoint(x: 6, y: 6)); p.addLine(to: CGPoint(x: 18, y: 18))
            p.move(to: CGPoint(x: 18, y: 6)); p.addLine(to: CGPoint(x: 6, y: 18))
        }, for: .normal)
        refreshScrubber()
    }

    /// En vertical no caben filtros y mini reproductor en la misma línea: el mini baja a una segunda línea.
    private func placeMini() {
        let room = view.bounds.width - view.safeAreaInsets.right - 18 - 320
        let filtersEnd = view.safeAreaInsets.left + 8 + 44 + 14 + filters.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width
        let second = filtersEnd + 16 > room
        if miniSecondRow?.isActive != second {
            miniTopRow?.isActive = !second
            miniSecondRow?.isActive = second
        }
        let top: CGFloat = second && !mini.isHidden ? 80 + 68 : 80
        if collectionTop?.constant != top { collectionTop?.constant = top }
    }

    private func setKind(_ k: Kind) {
        guard k != kind, flippedIndex == nil else { return }
        kind = k
        for (i, b) in filterPills.enumerated() { b.isOn = i == k.rawValue }
        loadItems()
        centered = -1
        collection.reloadData()
        collection.setContentOffset(.zero, animated: false)
        updateCentered()
        refreshScrubber()
    }

    private func refreshScrubber() {
        guard pro else { return }
        scrubber.isHidden = kind == .recent || albums.count < 8
        scrubber.available = Set(albums.map { sortLetter($0) })
        if albums.indices.contains(centered) { scrubber.current = sortLetter(albums[centered]) }
    }

    private func jump(to letter: String) {
        let order = AZScrubber.letters
        guard let li = order.firstIndex(of: letter) else { return }
        // Primera portada con esa letra, o la siguiente que exista.
        let idx = albums.firstIndex { (order.firstIndex(of: sortLetter($0)) ?? 0) >= li } ?? max(albums.count - 1, 0)
        collection.setContentOffset(CGPoint(x: CGFloat(idx) * layout.itemSize.width, y: 0), animated: false)
        updateCentered()
    }

    private func openProPlayer() {
        guard PlayerEngine.shared.current != nil, presentedViewController == nil else { return }
        let vc = IPadNowPlayingViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func dismissPresented() { presentedViewController?.dismiss(animated: true) }

    private func updateCentered() {
        guard layout.itemSize.width > 0, !albums.isEmpty else { titleLabel.text = albums.isEmpty ? "Sin álbumes" : nil; return }
        let i = Int((collection.contentOffset.x / layout.itemSize.width).rounded())
        let idx = min(max(i, 0), albums.count - 1)
        guard idx != centered else { return }
        centered = idx
        titleLabel.text = albums[idx].title
        artistLabel.text = albums[idx].artist
        if pro { scrubber.current = sortLetter(albums[idx]) }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { updateCentered() }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { albums.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let c = collectionView.dequeueReusableCell(withReuseIdentifier: "c", for: indexPath) as! CoverCell
        c.configure(albums[indexPath.item], side: max(layout.itemSize.height, 120))
        c.isHidden = indexPath.item == flippedIndex
        return c
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if indexPath.item == centered {
            openAlbum(indexPath.item)
        } else {
            collection.setContentOffset(CGPoint(x: CGFloat(indexPath.item) * layout.itemSize.width, y: 0), animated: true)
        }
    }

    // MARK: Volteo de la portada

    private func panelFrame() -> CGRect {
        let cf = collection.frame
        if pro {
            let portrait = view.bounds.height > view.bounds.width
            let w = min(640, view.bounds.width * (portrait ? 0.88 : 0.7))
            let h = min(max(cf.height * (portrait ? 0.8 : 1) + 30, 400), view.bounds.height - 140, portrait ? 600 : 470)
            return CGRect(x: view.bounds.midX - w / 2, y: cf.midY - h / 2, width: w, height: h)
        }
        let h = min(cf.height + 20, view.bounds.height - 24)
        let w = min(max(h * 1.12, 300), view.bounds.width * 0.46, 380)
        return CGRect(x: view.bounds.midX - w / 2, y: max(cf.midY - h / 2, 8), width: w, height: h)
    }

    private func layoutFlip() {
        front.frame = flipContainer.bounds
        back.frame = flipContainer.bounds
        book.frame = flipContainer.bounds
        book.setNeedsLayout(); book.layoutIfNeeded()
    }

    private func coverFrame(_ i: Int) -> CGRect? {
        guard let cell = collection.cellForItem(at: IndexPath(item: i, section: 0)) as? CoverCell else { return nil }
        return cell.convert(cell.art.frame, to: view)
    }

    private func openAlbum(_ i: Int) {
        guard !animating, flippedIndex == nil, albums.indices.contains(i) else { return }
        guard let start = coverFrame(i), let cell = collection.cellForItem(at: IndexPath(item: i, section: 0)) as? CoverCell else { return }
        animating = true
        flippedIndex = i
        front.image = cell.art.image
        let a = albums[i]
        if pro { book.show(a, image: cell.art.image, editable: kind == .albums || kind == .recent) } else { back.show(a, image: cell.art.image) }
        front.isHidden = false; backView.isHidden = true
        flipContainer.frame = start
        layoutFlip()
        flipContainer.isHidden = false
        cell.isHidden = true
        collection.isScrollEnabled = false
        themeChanged()
        let target = panelFrame()
        UIView.animate(withDuration: 0.25, delay: 0, options: .curveEaseOut, animations: {
            self.dim.alpha = 1
            self.info.alpha = 0
            // Mientras crece, la portada se ve de frente; el contenido se ajusta en el volteo.
            let side = min(target.width, target.height)
            self.flipContainer.frame = CGRect(x: target.midX - side / 2, y: target.midY - side / 2, width: side, height: side)
            self.layoutFlip()
        }) { _ in
            UIView.transition(with: self.flipContainer, duration: 0.45, options: [.transitionFlipFromRight], animations: {
                self.flipContainer.frame = target
                self.layoutFlip()
                self.front.isHidden = true
                self.backView.isHidden = false
            }) { _ in self.animating = false }
        }
    }

    private func closeAlbum(completion: (() -> Void)? = nil) {
        guard let i = flippedIndex, !animating else { completion?(); return }
        animating = true
        let target = coverFrame(i)
        let cur = flipContainer.frame
        let side = min(cur.width, cur.height)
        UIView.transition(with: flipContainer, duration: 0.4, options: [.transitionFlipFromLeft], animations: {
            self.flipContainer.frame = CGRect(x: cur.midX - side / 2, y: cur.midY - side / 2, width: side, height: side)
            self.layoutFlip()
            self.front.isHidden = false
            self.backView.isHidden = true
        }) { _ in
            UIView.animate(withDuration: 0.22, delay: 0, options: .curveEaseIn, animations: {
                if let t = target { self.flipContainer.frame = t; self.layoutFlip() }
                self.dim.alpha = 0
                self.info.alpha = 1
            }) { _ in
                self.flipContainer.isHidden = true
                self.flippedIndex = nil
                self.collection.cellForItem(at: IndexPath(item: i, section: 0))?.isHidden = false
                self.collection.isScrollEnabled = true
                self.animating = false
                self.themeChanged()
                completion?()
            }
        }
    }

    private func pick(_ row: Int) {
        guard let i = flippedIndex else { return }
        PlayerEngine.shared.play(albums[i].tracks, startAt: row)
        if pro {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.closeAlbum { self?.openProPlayer() } }
            return
        }
        // Igual que el iPod: un momento después pasa a la pantalla de reproducción.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.closeAlbum { self?.showPlayer() }
        }
    }

    // MARK: Reproductor horizontal

    func showPlayer() {
        guard PlayerEngine.shared.current != nil, !isShowingPlayer else { return }
        isShowingPlayer = true
        player.refresh()
        player.isHidden = false
        themeChanged()
        UIView.animate(withDuration: 0.3) {
            self.player.alpha = 1
            self.collection.alpha = 0
            self.info.alpha = 0
        }
    }

    private func hidePlayer() {
        guard isShowingPlayer else { return }
        isShowingPlayer = false
        // Vuelve con la portada de lo que está sonando al centro.
        if let cur = PlayerEngine.shared.current, let i = albums.firstIndex(where: { $0.tracks.contains { $0.id == cur.id } }) {
            collection.setContentOffset(CGPoint(x: CGFloat(i) * layout.itemSize.width, y: 0), animated: false)
            updateCentered()
        }
        UIView.animate(withDuration: 0.3, animations: {
            self.player.alpha = 0
            self.collection.alpha = 1
            self.info.alpha = 1
        }) { _ in self.player.isHidden = true; self.themeChanged() }
    }
}

/// Barra A–Z del carrusel en iPad: arrastrar el dedo salta a esa letra.
final class AZScrubber: UIControl {
    static let letters = ["#"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) }
    var onLetter: ((String) -> Void)?
    var available = Set<String>() { didSet { refresh() } }
    var current = "" { didSet { if current != oldValue { refresh() } } }
    private var labels: [UILabel] = []
    private let track = UIView()
    private let thumb = UIView()
    private var last = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        track.layer.cornerRadius = 3
        track.isUserInteractionEnabled = false
        thumb.layer.cornerRadius = 9
        thumb.isUserInteractionEnabled = false
        addSubview(track); addSubview(thumb)
        for l in AZScrubber.letters {
            let lb = UILabel(); lb.text = l; lb.font = Fonts.body(12, .medium); lb.textAlignment = .center
            addSubview(lb); labels.append(lb)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Settings.changed, object: nil)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    deinit { NotificationCenter.default.removeObserver(self) }

    override func layoutSubviews() {
        super.layoutSubviews()
        track.frame = CGRect(x: 0, y: 6, width: bounds.width, height: 6)
        let step = bounds.width / CGFloat(labels.count)
        for (i, l) in labels.enumerated() { l.frame = CGRect(x: CGFloat(i) * step, y: 22, width: step, height: 22) }
        if let i = AZScrubber.letters.firstIndex(of: current) {
            thumb.frame = CGRect(x: (CGFloat(i) + 0.5) * step - 26, y: 0, width: 52, height: 18)
            thumb.isHidden = false
        } else { thumb.isHidden = true }
    }

    @objc private func refresh() {
        let theme = Theme.current
        track.backgroundColor = theme.track
        thumb.backgroundColor = theme.fg2
        for (i, l) in labels.enumerated() {
            let letter = AZScrubber.letters[i]
            l.textColor = letter == current ? theme.accentText : (available.contains(letter) ? theme.fg2 : theme.fg3.withAlphaComponent(0.4))
            l.font = Fonts.body(12, letter == current ? .bold : .medium)
        }
        setNeedsLayout()
    }

    private func pick(_ t: UITouch) {
        let x = max(0, min(bounds.width - 1, t.location(in: self).x))
        let i = Int(x / (bounds.width / CGFloat(AZScrubber.letters.count)))
        let l = AZScrubber.letters[min(i, AZScrubber.letters.count - 1)]
        if l != last { last = l; current = l; onLetter?(l) }
    }
    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool { last = ""; pick(touch); return true }
    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool { pick(touch); return true }
}

/// Álbum abierto «como libro» en el carrusel del iPad: datos a la izquierda, canciones a la derecha.
final class AlbumBookPanel: GlassView, UITableViewDataSource, UITableViewDelegate {
    private let art = UIImageView()
    private let title = UILabel(), artist = UILabel(), info = UILabel()
    private let play = PillButton(title: "Reproducir", height: 36)
    private let shuffle = PillButton(title: "Aleatorio", height: 36)
    private let edit = UIButton(type: .system)
    private let flip = iconButton(Icons.flipBack, size: 36)
    private let divider = UIView()
    private let table = UITableView(frame: .zero, style: .plain)
    private var tracks: [Track] = []
    var onPick: ((Int) -> Void)?
    var onPlay: ((Bool) -> Void)?
    var onEdit: (() -> Void)?
    var onClose: (() -> Void)?

    init() {
        super.init(cornerRadius: 18)
        art.contentMode = .scaleAspectFill; art.clipsToBounds = true; art.layer.cornerRadius = 10
        title.font = Fonts.body(18, .bold); title.numberOfLines = 2
        artist.font = Fonts.body(13, .semibold)
        info.font = Fonts.body(11); info.numberOfLines = 2
        play.isOn = true
        play.addAction { [weak self] in self?.onPlay?(false) }
        shuffle.addAction { [weak self] in self?.onPlay?(true) }
        edit.setTitle("✎ Editar datos", for: .normal)
        edit.titleLabel?.font = Fonts.body(13, .semibold)
        edit.addAction { [weak self] in self?.onEdit?() }
        flip.addAction { [weak self] in self?.onClose?() }
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.rowHeight = 32
        table.dataSource = self; table.delegate = self
        table.register(FlipTrackCell.self, forCellReuseIdentifier: "f")
        table.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        for v in [art, title, artist, info, play, shuffle, edit, flip, divider, table] as [UIView] { contentView.addSubview(v); v.useFrames() }
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PlayerEngine.changed, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Se usa el tamaño del panel (el contenedor interno a veces aún no se ha acomodado tras el volteo).
        let b = bounds
        contentView.frame = b
        let lw: CGFloat = min(240, b.width * 0.4)
        // Botones abajo; la portada usa lo que sobre (y deja la esquina libre para el botón de voltear).
        edit.frame = CGRect(x: 20, y: b.height - 40, width: lw - 40, height: 28)
        let buttonsTop = (edit.isHidden ? b.height - 56 : b.height - 40 - 44) - 44
        let side = max(min(lw - 76, b.height * 0.42, buttonsTop - 20 - 12 - 110), 60)
        art.frame = CGRect(x: 20, y: 20, width: side, height: side)
        flip.frame = CGRect(x: lw - 44, y: 14, width: 36, height: 36)
        var y = art.frame.maxY + 10
        for (l, h) in [(title, CGFloat(46)), (artist, CGFloat(18)), (info, CGFloat(30))] {
            let fit = l.sizeThatFits(CGSize(width: lw - 40, height: h)).height
            l.frame = CGRect(x: 20, y: y, width: lw - 40, height: min(fit, h)); y = l.frame.maxY + 3
        }
        shuffle.frame = CGRect(x: 20, y: edit.isHidden ? b.height - 56 : edit.frame.minY - 44, width: lw - 40, height: 36)
        play.frame = CGRect(x: 20, y: shuffle.frame.minY - 44, width: lw - 40, height: 36)
        divider.frame = CGRect(x: lw, y: 0, width: 1 / UIScreen.main.scale, height: b.height)
        table.frame = CGRect(x: lw + 6, y: 0, width: b.width - lw - 12, height: b.height)
    }

    func show(_ album: Album, image: UIImage?, editable: Bool) {
        tracks = album.tracks
        art.image = image
        title.text = album.title
        artist.text = album.artist
        let n = tracks.count
        let year = tracks.map { $0.year }.first { $0 > 0 }
        let genre = tracks.first?.genre.nonEmpty
        let mins = Int(tracks.reduce(0) { $0 + $1.duration } / 60)
        info.text = [genre, year.map { "\($0)" }, "\(n) \(n == 1 ? "canción" : "canciones")", "\(mins) min"].compactMap { $0 }.joined(separator: " · ")
        edit.isHidden = !editable
        let theme = Theme.current
        title.textColor = theme.fg; artist.textColor = theme.accentText; info.textColor = theme.fg2
        edit.tintColor = theme.fg2; flip.tintColor = theme.fg2
        divider.backgroundColor = theme.line
        table.reloadData()
        setNeedsLayout()
        if let cur = PlayerEngine.shared.current, let i = tracks.firstIndex(where: { $0.id == cur.id }) {
            layoutIfNeeded()
            table.scrollToRow(at: IndexPath(row: i, section: 0), at: .middle, animated: false)
        } else if !tracks.isEmpty {
            table.setContentOffset(CGPoint(x: 0, y: -table.contentInset.top), animated: false)
        }
    }

    @objc private func reload() { table.reloadData() }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { tracks.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = tableView.dequeueReusableCell(withIdentifier: "f", for: indexPath) as! FlipTrackCell
        let t = tracks[indexPath.row]
        c.configure(t, n: indexPath.row + 1, playing: PlayerEngine.shared.current?.id == t.id)
        return c
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) { onPick?(indexPath.row) }
}
