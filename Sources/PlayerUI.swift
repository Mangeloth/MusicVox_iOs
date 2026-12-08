import UIKit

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
        let column = UIStackView(arrangedSubviews: [art, info, slider, times, controls])
        column.axis = .vertical; column.spacing = 14
        column.setCustomSpacing(26, after: art)
        column.setCustomSpacing(4, after: slider)
        column.setCustomSpacing(18, after: times)
        column.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(column)
        view.addSubview(closeButton)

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

    @objc private func refresh() {
        let p = PlayerEngine.shared, theme = Theme.current
        setNeedsStatusBarAppearanceUpdate()
        guard let t = p.current else { titleLabel.text = "Nada en reproducción"; artistLabel.text = nil; return }
        titleLabel.text = t.title
        artistLabel.text = "\(t.artist) — \(t.album)"
        sourceLabel.text = t.isSynced ? (t.playableURL == nil ? "ITUNES · PROTEGIDA" : "ITUNES") : "ARCHIVO"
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
