import UIKit
import AVKit

// MARK: - Íconos de reproducción (rellenos)

extension Icons {
    static func filled(size: CGFloat = 24, draw: (UIBezierPath) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            let p = UIBezierPath()
            UIContext.scale(size / 24)
            draw(p)
            UIColor.black.setFill()
            p.fill()
        }.withRenderingMode(.alwaysTemplate)
    }

    private static func triangle(_ p: UIBezierPath, x: CGFloat, w: CGFloat, top: CGFloat = 5, bottom: CGFloat = 19) {
        let mid = (top + bottom) / 2
        p.move(to: CGPoint(x: x, y: top)); p.addLine(to: CGPoint(x: x + w, y: mid)); p.addLine(to: CGPoint(x: x, y: bottom)); p.close()
    }

    static func play(_ size: CGFloat = 24) -> UIImage { filled(size: size) { p in
        p.move(to: CGPoint(x: 7, y: 4.5)); p.addLine(to: CGPoint(x: 19.5, y: 12)); p.addLine(to: CGPoint(x: 7, y: 19.5)); p.close()
    } }
    static func pause(_ size: CGFloat = 24) -> UIImage { filled(size: size) { p in
        p.append(UIBezierPath(roundedRect: CGRect(x: 6, y: 4.5, width: 4.2, height: 15), cornerRadius: 1.2))
        p.append(UIBezierPath(roundedRect: CGRect(x: 13.8, y: 4.5, width: 4.2, height: 15), cornerRadius: 1.2))
    } }
    static func next(_ size: CGFloat = 24) -> UIImage { filled(size: size) { p in
        triangle(p, x: 3, w: 9, top: 6, bottom: 18); triangle(p, x: 11, w: 9, top: 6, bottom: 18)
        p.append(UIBezierPath(rect: CGRect(x: 19.5, y: 6, width: 2, height: 12)))
    } }
    static func previous(_ size: CGFloat = 24) -> UIImage {
        let img = next(size)
        return UIGraphicsImageRenderer(size: img.size).image { ctx in
            ctx.cgContext.translateBy(x: img.size.width, y: 0); ctx.cgContext.scaleBy(x: -1, y: 1)
            img.draw(at: .zero)
        }.withRenderingMode(.alwaysTemplate)
    }
    static var shuffle: UIImage { image { p in
        p.move(to: CGPoint(x: 3, y: 7)); p.addLine(to: CGPoint(x: 7, y: 7)); p.addLine(to: CGPoint(x: 15, y: 17)); p.addLine(to: CGPoint(x: 20, y: 17))
        p.move(to: CGPoint(x: 3, y: 17)); p.addLine(to: CGPoint(x: 7, y: 17)); p.addLine(to: CGPoint(x: 15, y: 7)); p.addLine(to: CGPoint(x: 20, y: 7))
        p.move(to: CGPoint(x: 17, y: 4)); p.addLine(to: CGPoint(x: 20, y: 7)); p.addLine(to: CGPoint(x: 17, y: 10))
        p.move(to: CGPoint(x: 17, y: 14)); p.addLine(to: CGPoint(x: 20, y: 17)); p.addLine(to: CGPoint(x: 17, y: 20))
    } }
    static var repeatAll: UIImage { image { p in
        p.move(to: CGPoint(x: 4, y: 11)); p.addLine(to: CGPoint(x: 4, y: 8)); p.addLine(to: CGPoint(x: 19, y: 8))
        p.move(to: CGPoint(x: 16, y: 5)); p.addLine(to: CGPoint(x: 19, y: 8)); p.addLine(to: CGPoint(x: 16, y: 11))
        p.move(to: CGPoint(x: 20, y: 13)); p.addLine(to: CGPoint(x: 20, y: 16)); p.addLine(to: CGPoint(x: 5, y: 16))
        p.move(to: CGPoint(x: 8, y: 13)); p.addLine(to: CGPoint(x: 5, y: 16)); p.addLine(to: CGPoint(x: 8, y: 19))
    } }
    static func folder(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 28, height: 28)).image { _ in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 3, y: 7)); p.addLine(to: CGPoint(x: 10, y: 7)); p.addLine(to: CGPoint(x: 12.5, y: 9.5))
            p.addLine(to: CGPoint(x: 25, y: 9.5)); p.addLine(to: CGPoint(x: 25, y: 22)); p.addLine(to: CGPoint(x: 3, y: 22)); p.close()
            p.lineWidth = 2; p.lineJoinStyle = .round
            color.setStroke(); p.stroke()
        }
    }
    static var playlists: UIImage { image { p in
        p.move(to: CGPoint(x: 4, y: 6)); p.addLine(to: CGPoint(x: 15, y: 6))
        p.move(to: CGPoint(x: 4, y: 11)); p.addLine(to: CGPoint(x: 15, y: 11))
        p.move(to: CGPoint(x: 4, y: 16)); p.addLine(to: CGPoint(x: 10, y: 16))
        p.append(UIBezierPath(ovalIn: CGRect(x: 13, y: 15, width: 4, height: 4)))
        p.move(to: CGPoint(x: 17, y: 17)); p.addLine(to: CGPoint(x: 17, y: 8)); p.addLine(to: CGPoint(x: 21, y: 9))
    } }
    static var lyrics: UIImage { image { p in
        p.append(UIBezierPath(roundedRect: CGRect(x: 3.5, y: 4.5, width: 17, height: 12), cornerRadius: 3))
        p.move(to: CGPoint(x: 8, y: 16.5)); p.addLine(to: CGPoint(x: 7, y: 20.5)); p.addLine(to: CGPoint(x: 12, y: 16.5))
        p.move(to: CGPoint(x: 7.5, y: 9)); p.addLine(to: CGPoint(x: 16.5, y: 9))
        p.move(to: CGPoint(x: 7.5, y: 12.5)); p.addLine(to: CGPoint(x: 13, y: 12.5))
    } }
    static var queue: UIImage { image { p in
        p.move(to: CGPoint(x: 4, y: 6)); p.addLine(to: CGPoint(x: 20, y: 6))
        p.move(to: CGPoint(x: 4, y: 12)); p.addLine(to: CGPoint(x: 20, y: 12))
        p.move(to: CGPoint(x: 4, y: 18)); p.addLine(to: CGPoint(x: 13, y: 18))
        p.move(to: CGPoint(x: 16, y: 15.5)); p.addLine(to: CGPoint(x: 20, y: 18)); p.addLine(to: CGPoint(x: 16, y: 20.5))
    } }
    static var more: UIImage { filled { p in
        for x in [5.0, 12.0, 19.0] { p.append(UIBezierPath(ovalIn: CGRect(x: x - 1.8, y: 10.2, width: 3.6, height: 3.6))) }
    } }
    static var chevronDown: UIImage { image { p in
        p.move(to: CGPoint(x: 5, y: 9)); p.addLine(to: CGPoint(x: 12, y: 16)); p.addLine(to: CGPoint(x: 19, y: 9))
    } }
}

/// Imagen con esquinas redondeadas que carga la carátula de una canción.
final class ArtworkView: UIImageView {
    private var token: String?

    init(radius: CGFloat) {
        super.init(frame: .zero)
        layer.cornerRadius = radius
        clipsToBounds = true
        contentMode = .scaleAspectFill
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func load(_ track: Track?, size: CGFloat, fallback: String) {
        contentMode = .scaleAspectFill
        image = ArtworkCache.placeholder(fallback, size: size)
        guard let track = track else { token = nil; return }
        token = track.id
        ArtworkCache.shared.image(for: track, size: size) { [weak self] img in
            guard let self = self, self.token == track.id, let img = img else { return }
            self.image = img
        }
    }
}

func iconButton(_ image: UIImage, size: CGFloat = 44) -> UIButton {
    let b = UIButton(type: .system)
    b.setImage(image, for: .normal)
    b.translatesAutoresizingMaskIntoConstraints = false
    b.widthAnchor.constraint(equalToConstant: size).isActive = true
    b.heightAnchor.constraint(equalToConstant: size).isActive = true
    return b
}

// MARK: - Mini reproductor

final class MiniPlayerView: GlassView {
    private let art = ArtworkView(radius: 8)
    private let title = UILabel()
    private let subtitle = UILabel()
    private let playButton = iconButton(Icons.play(), size: 40)
    private let nextButton = iconButton(Icons.next(), size: 40)
    private let bar = UIView()
    private var barWidth: NSLayoutConstraint?
    var onOpen: (() -> Void)?

    init() {
        super.init(cornerRadius: 16)
        title.font = Fonts.body(14, .semibold)
        subtitle.font = Fonts.body(12)
        let texts = UIStackView(arrangedSubviews: [title, subtitle])
        texts.axis = .vertical; texts.spacing = 1
        let row = UIStackView(arrangedSubviews: [art, texts, playButton, nextButton])
        row.axis = .horizontal; row.spacing = 10; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.backgroundColor = Theme.accent
        contentView.addSubview(bar)
        let w = bar.widthAnchor.constraint(equalToConstant: 0)
        barWidth = w
        NSLayoutConstraint.activate([
            art.widthAnchor.constraint(equalToConstant: 42), art.heightAnchor.constraint(equalToConstant: 42),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            row.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            bar.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            bar.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            bar.heightAnchor.constraint(equalToConstant: 2), w
        ])
        playButton.addAction { PlayerEngine.shared.togglePlay() }
        nextButton.addAction { PlayerEngine.shared.next() }
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(open)))
        NotificationCenter.default.addObserver(self, selector: #selector(reloadPlayer), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(progress), name: PlayerEngine.progress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reloadPlayer), name: Settings.changed, object: nil)
        reloadPlayer()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    @objc private func open() { onOpen?() }

    @objc private func reloadPlayer() {
        let p = PlayerEngine.shared, theme = Theme.current
        title.text = p.current?.title
        subtitle.text = p.current.map { "\($0.artist) · \($0.album)" }
        title.textColor = theme.fg
        subtitle.textColor = theme.fg2
        playButton.tintColor = theme.fg
        nextButton.tintColor = theme.fg
        playButton.setImage(p.isPlaying ? Icons.pause() : Icons.play(), for: .normal)
        art.load(p.current, size: 42, fallback: p.current?.album ?? "♪")
        progress()
    }

    @objc private func progress() {
        let p = PlayerEngine.shared
        let f = p.duration > 0 ? CGFloat(p.currentTime / p.duration) : 0
        barWidth?.constant = bounds.width * min(max(f, 0), 1)
    }
}

// MARK: - Pantalla "Reproduciendo"

final class NowPlayingViewController: UIViewController {
    private let background = STGBackgroundView()
    private let art = ArtworkView(radius: 14)
    private let titleLabel = UILabel()
    private let artistLabel = UILabel()
    private let slider = UISlider()
    private let elapsed = UILabel()
    private let remaining = UILabel()
    private let playButton = iconButton(Icons.play(44), size: 72)
    private let prevButton = iconButton(Icons.previous(34), size: 60)
    private let nextButton = iconButton(Icons.next(34), size: 60)
    private let shuffleButton = iconButton(Icons.shuffle, size: 44)
    private let repeatButton = iconButton(Icons.repeatAll, size: 44)
    private let repeatOne = UILabel()
    private let closeButton = iconButton(Icons.chevronDown, size: 44)
    private let sourceLabel = UILabel()
    private var scrubbing = false
    private let lyricsView = LyricsView()
    private var showingLyrics = false
    private let lyricsButton = iconButton(Icons.lyrics, size: 44)
    private let queueButton = iconButton(Icons.queue, size: 44)
    private let audioButton = iconButton(Icons.settings, size: 44)
    private let moreButton = iconButton(Icons.more, size: 44)
    private let routePicker = AVRoutePickerView()

    override var preferredStatusBarStyle: UIStatusBarStyle { Theme.current.statusBar }

    override func viewDidLoad() {
        super.viewDidLoad()
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)

        titleLabel.font = Fonts.body(22, .bold)
        titleLabel.numberOfLines = 2
        artistLabel.font = Fonts.body(17)
        sourceLabel.font = Fonts.body(12, .semibold)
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

        let times = UIStackView(arrangedSubviews: [elapsed, remaining])
        times.distribution = .fillEqually
        let controls = UIStackView(arrangedSubviews: [shuffleButton, prevButton, playButton, nextButton, repeatButton])
        controls.axis = .horizontal; controls.distribution = .equalSpacing; controls.alignment = .center
        let info = UIStackView(arrangedSubviews: [sourceLabel, titleLabel, artistLabel])
        info.axis = .vertical; info.spacing = 4
        routePicker.translatesAutoresizingMaskIntoConstraints = false
        routePicker.widthAnchor.constraint(equalToConstant: 44).isActive = true
        routePicker.heightAnchor.constraint(equalToConstant: 44).isActive = true
        let tools = UIStackView(arrangedSubviews: [lyricsButton, queueButton, routePicker, audioButton, moreButton])
        tools.axis = .horizontal; tools.distribution = .equalSpacing; tools.alignment = .center
        let column = UIStackView(arrangedSubviews: [art, info, slider, times, controls, tools])
        column.axis = .vertical; column.spacing = 14
        column.setCustomSpacing(26, after: art)
        column.setCustomSpacing(4, after: slider)
        column.setCustomSpacing(18, after: times)
        column.setCustomSpacing(14, after: controls)
        column.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(column)
        view.addSubview(closeButton)
        lyricsView.translatesAutoresizingMaskIntoConstraints = false
        lyricsView.isHidden = true
        view.addSubview(lyricsView)

        let g = view.safeAreaLayoutGuide
        let artSide = art.widthAnchor.constraint(equalTo: column.widthAnchor)
        artSide.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor), background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.topAnchor.constraint(equalTo: view.topAnchor), background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            closeButton.topAnchor.constraint(equalTo: g.topAnchor, constant: 4),
            closeButton.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            column.centerXAnchor.constraint(equalTo: g.centerXAnchor),
            column.centerYAnchor.constraint(equalTo: g.centerYAnchor, constant: 16),
            column.leadingAnchor.constraint(greaterThanOrEqualTo: g.leadingAnchor, constant: 28),
            column.widthAnchor.constraint(lessThanOrEqualToConstant: 460),
            column.topAnchor.constraint(greaterThanOrEqualTo: closeButton.bottomAnchor, constant: 4),
            column.bottomAnchor.constraint(lessThanOrEqualTo: g.bottomAnchor, constant: -12),
            art.heightAnchor.constraint(equalTo: art.widthAnchor),
            artSide,
            lyricsView.leadingAnchor.constraint(equalTo: column.leadingAnchor, constant: -8),
            lyricsView.trailingAnchor.constraint(equalTo: column.trailingAnchor, constant: 8),
            lyricsView.topAnchor.constraint(equalTo: art.topAnchor),
            lyricsView.bottomAnchor.constraint(equalTo: info.bottomAnchor),
            repeatOne.centerXAnchor.constraint(equalTo: repeatButton.centerXAnchor),
            repeatOne.centerYAnchor.constraint(equalTo: repeatButton.centerYAnchor)
        ])
        let fill = column.widthAnchor.constraint(equalTo: g.widthAnchor, constant: -56)
        fill.priority = UILayoutPriority(999)
        fill.isActive = true

        closeButton.addAction { [weak self] in self?.dismiss(animated: true) }
        playButton.addAction { PlayerEngine.shared.togglePlay() }
        prevButton.addAction { PlayerEngine.shared.previous() }
        nextButton.addAction { PlayerEngine.shared.next() }
        shuffleButton.addAction { PlayerEngine.shared.toggleShuffle() }
        repeatButton.addAction { PlayerEngine.shared.cycleRepeat() }
        lyricsButton.addAction { [weak self] in self?.toggleLyrics() }
        queueButton.addAction { [weak self] in
            let nav = GlassNavigationController(rootViewController: QueueViewController())
            nav.modalPresentationStyle = .fullScreen
            self?.present(nav, animated: true)
        }
        audioButton.addAction { [weak self] in self?.presentInNav(AudioViewController()) }
        moreButton.addAction { [weak self] in self?.showMore() }
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(close))
        swipe.direction = .down
        view.addGestureRecognizer(swipe)

        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(progress), name: PlayerEngine.progress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Settings.changed, object: nil)
        refresh()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func close() { dismiss(animated: true) }

    private func toggleLyrics() {
        showingLyrics.toggle()
        if showingLyrics { lyricsView.show(PlayerEngine.shared.current) }
        lyricsView.isHidden = false
        UIView.animate(withDuration: 0.25, animations: {
            self.lyricsView.alpha = self.showingLyrics ? 1 : 0
            self.art.alpha = self.showingLyrics ? 0 : 1
            self.titleLabel.alpha = self.art.alpha; self.artistLabel.alpha = self.art.alpha; self.sourceLabel.alpha = self.art.alpha
        }) { _ in self.lyricsView.isHidden = !self.showingLyrics }
        refresh()
    }

    private func presentInNav(_ vc: UIViewController) {
        let nav = GlassNavigationController(rootViewController: vc)
        vc.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(dismissPresented))
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    @objc private func dismissPresented() { presentedViewController?.dismiss(animated: true) }

    private func showMore() {
        guard let t = PlayerEngine.shared.current else { return }
        let a = UIAlertController(title: t.title, message: "\(t.artist) — \(t.album)", preferredStyle: .actionSheet)
        let albumTracks = LibraryStore.shared.albums.first { $0.tracks.contains { $0.id == t.id } }?.tracks ?? [t]
        a.addAction(UIAlertAction(title: "Datos y carátula del álbum", style: .default) { [weak self] _ in
            self?.presentInNav(AlbumMetadataViewController(tracks: albumTracks))
        })
        a.addAction(UIAlertAction(title: "Tocar el álbum completo", style: .default) { _ in
            if let i = albumTracks.firstIndex(where: { $0.id == t.id }) { PlayerEngine.shared.play(albumTracks, startAt: i) }
        })
        a.addAction(UIAlertAction(title: "Buscar la letra otra vez", style: .default) { [weak self] _ in
            guard let self = self else { return }
            LyricsStore.shared.remove(t)
            self.lyricsView.show(nil)
            if !self.showingLyrics { self.toggleLyrics() } else { self.lyricsView.show(t) }
        })
        a.addAction(UIAlertAction(title: "Temporizador para dormir", style: .default) { [weak self] _ in self?.presentInNav(AudioViewController()) })
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = moreButton
        a.popoverPresentationController?.sourceRect = moreButton.bounds
        present(a, animated: true)
    }

    @objc private func refresh() {
        let p = PlayerEngine.shared, theme = Theme.current
        setNeedsStatusBarAppearanceUpdate()
        guard let t = p.current else { titleLabel.text = "Nada en reproducción"; artistLabel.text = nil; return }
        titleLabel.text = t.title
        artistLabel.text = "\(t.artist) — \(t.album)"
        sourceLabel.text = t.isCloud ? (t.cloudFile.flatMap { CloudStore.shared.account($0.account)?.kind.title.uppercased() } ?? "NUBE") + (t.isRemote ? " · EN LA NUBE" : "") : t.isSynced ? (t.playableURL == nil ? "ITUNES · PROTEGIDA" : "ITUNES") : "ARCHIVO"
        art.load(t, size: 600, fallback: t.album)
        titleLabel.textColor = theme.fg
        artistLabel.textColor = theme.fg2
        sourceLabel.textColor = theme.accentText
        elapsed.textColor = theme.fg2; remaining.textColor = theme.fg2
        slider.maximumTrackTintColor = theme.track
        slider.thumbTintColor = theme.fg
        for b in [playButton, prevButton, nextButton, closeButton] { b.tintColor = theme.fg }
        playButton.setImage(p.isPlaying ? Icons.pause(44) : Icons.play(44), for: .normal)
        shuffleButton.tintColor = p.shuffle ? theme.accentText : theme.fg3
        repeatButton.tintColor = p.repeatMode == .off ? theme.fg3 : theme.accentText
        repeatOne.isHidden = p.repeatMode != .one
        repeatOne.textColor = theme.accentText
        for b in [queueButton, audioButton, moreButton] { b.tintColor = theme.fg2 }
        lyricsButton.tintColor = showingLyrics ? theme.accentText : theme.fg2
        routePicker.tintColor = theme.fg2
        routePicker.activeTintColor = theme.accentText
        if showingLyrics { lyricsView.show(t) }
        lyricsView.applyTheme()
        progress()
    }

    @objc private func progress() {
        guard !scrubbing else { return }
        let p = PlayerEngine.shared
        slider.maximumValue = Float(max(p.duration, 1))
        slider.value = Float(p.currentTime)
        if showingLyrics { lyricsView.update(time: p.currentTime) }
        elapsed.text = formatTime(p.currentTime)
        remaining.text = "-" + formatTime(max(p.duration - p.currentTime, 0))
    }

    @objc private func scrubStart() { scrubbing = true }
    @objc private func scrubMove() {
        let p = PlayerEngine.shared
        elapsed.text = formatTime(TimeInterval(slider.value))
        remaining.text = "-" + formatTime(max(p.duration - TimeInterval(slider.value), 0))
    }
    @objc private func scrubEnd() {
        PlayerEngine.shared.seek(to: TimeInterval(slider.value))
        scrubbing = false
    }
}


/// La cola: lo que está sonando y lo que sigue. Tocar salta; deslizar quita; «Ordenar» permite mover.
final class QueueViewController: ListScreen, UITableViewDataSource, UITableViewDelegate {
    private lazy var table = styledTable()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "A continuación"
        table.dataSource = self
        table.delegate = self
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Ordenar", style: .plain, target: self, action: #selector(toggleEdit))
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PlayerEngine.changed, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let i = PlayerEngine.shared.index
        if i < PlayerEngine.shared.queue.count { table.scrollToRow(at: IndexPath(row: i, section: 0), at: .top, animated: false) }
    }

    @objc private func close() { dismiss(animated: true) }
    @objc private func reload() { if !table.isEditing { table.reloadData() } }
    @objc private func toggleEdit() {
        table.setEditing(!table.isEditing, animated: true)
        navigationItem.rightBarButtonItem?.title = table.isEditing ? "Listo" : "Ordenar"
        if !table.isEditing { table.reloadData() }
    }

    override func applyListTheme() { table.reloadData() }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { PlayerEngine.shared.queue.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TrackCell.id, for: indexPath) as! TrackCell
        let p = PlayerEngine.shared
        let t = p.queue[indexPath.row]
        cell.configure(t, showNumber: false, playing: indexPath.row == p.index)
        cell.contentView.alpha = indexPath.row < p.index ? 0.45 : 1
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        PlayerEngine.shared.jump(to: indexPath.row)
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool { indexPath.row != PlayerEngine.shared.index }
    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool { true }
    func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        tableView.isEditing ? .none : .delete
    }
    func tableView(_ tableView: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool { false }

    func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        PlayerEngine.shared.move(from: sourceIndexPath.row, to: destinationIndexPath.row)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.row != PlayerEngine.shared.index else { return nil }
        let del = UIContextualAction(style: .destructive, title: "Quitar") { _, _, done in
            PlayerEngine.shared.remove(at: indexPath.row)
            tableView.reloadData()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [del])
    }
}
