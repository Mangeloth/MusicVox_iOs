import UIKit

/// Base de todas las pantallas: fondo STG a pantalla completa (incluida la zona del notch) y una columna con scroll.
class BaseViewController: UIViewController {
    let background = STGBackgroundView()
    let scroll = UIScrollView()
    let stack = UIStackView()

    override var preferredStatusBarStyle: UIStatusBarStyle { Theme.current.statusBar }

    override func viewDidLoad() {
        super.viewDidLoad()
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        scroll.backgroundColor = .clear
        view.addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.topAnchor.constraint(equalTo: view.topAnchor),
            background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 640)
        ])
        // En pantallas angostas ocupa todo el ancho; en iPad se limita a 640 pt centrado.
        let fill = stack.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, constant: -40)
        fill.priority = UILayoutPriority(999)
        fill.isActive = true
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged), name: Settings.changed, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc func themeChanged() {
        setNeedsStatusBarAppearanceUpdate()
        applyTheme()
    }

    /// Las pantallas repintan aquí sus textos al cambiar el tema.
    func applyTheme() {}

    func makeTitle(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = Fonts.title(32)
        return l
    }

    func makeSection(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text.uppercased()
        l.font = Fonts.body(13, .semibold)
        return l
    }

    /// Cuadrícula de píldoras con `columns` columnas.
    func pillGrid(_ items: [UIView], columns: Int) -> UIView {
        let v = UIStackView()
        v.axis = .vertical; v.spacing = 8
        var i = 0
        while i < items.count {
            let row = UIStackView()
            row.axis = .horizontal; row.spacing = 8; row.distribution = .fillEqually
            for j in 0..<columns { row.addArrangedSubview(i + j < items.count ? items[i + j] : UIView()) }
            v.addArrangedSubview(row)
            i += columns
        }
        return v
    }

    /// Tarjeta de cristal que envuelve una vista.
    func glassCard(_ content: UIView, padding: UIEdgeInsets = UIEdgeInsets(top: 4, left: 14, bottom: 4, right: 14)) -> GlassView {
        let card = GlassView()
        content.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: padding.left),
            content.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -padding.right),
            content.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: padding.top),
            content.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -padding.bottom)
        ])
        return card
    }

    /// Fila con título, explicación y un interruptor.
    func toggleRow(_ title: String, _ subtitle: String, _ value: Bool, _ onChange: @escaping (Bool) -> Void) -> (UIView, UILabel, UILabel, UISwitch) {
        let t = UILabel(), st = UILabel()
        t.text = title; t.font = Fonts.body(16, .semibold); t.numberOfLines = 0
        st.text = subtitle; st.font = Fonts.body(12); st.numberOfLines = 0
        let texts = UIStackView(arrangedSubviews: [t, st])
        texts.axis = .vertical; texts.spacing = 2
        let sw = UISwitch()
        sw.isOn = value
        sw.onTintColor = Theme.accent
        sw.addAction(for: .valueChanged) { [weak sw] in onChange(sw?.isOn ?? false) }
        sw.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [texts, sw])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
        return (row, t, st, sw)
    }

    /// Fila tocable con título y detalle, para menús.
    func menuRow(_ title: String, _ detail: String, action: @escaping () -> Void) -> (UIControl, UILabel, UILabel) {
        let c = UIControl()
        let t = UILabel(), d = UILabel(), chevron = UILabel()
        t.text = title; t.font = Fonts.body(16, .semibold)
        d.text = detail; d.font = Fonts.body(12); d.numberOfLines = 0
        chevron.text = "›"; chevron.font = Fonts.body(24)
        chevron.textColor = Theme.current.fg3
        let texts = UIStackView(arrangedSubviews: [t, d])
        texts.axis = .vertical; texts.spacing = 2
        let row = UIStackView(arrangedSubviews: [texts, chevron])
        row.spacing = 10; row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: c.leadingAnchor), row.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            row.topAnchor.constraint(equalTo: c.topAnchor, constant: 12), row.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -12)
        ])
        c.addAction(action)
        return (c, t, d)
    }

    /// Tarjeta de cristal con un título y un texto.
    func makeInfoCard(title: String, body: String) -> (GlassView, UILabel, UILabel) {
        let card = GlassView()
        let t = UILabel(), b = UILabel()
        t.text = title; t.font = Fonts.body(17, .semibold); t.numberOfLines = 0
        b.text = body; b.font = Fonts.body(14); b.numberOfLines = 0
        let s = UIStackView(arrangedSubviews: [t, b])
        s.axis = .vertical; s.spacing = 6
        s.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 16),
            s.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -16),
            s.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 14),
            s.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -14)
        ])
        return (card, t, b)
    }
}

/// Inicio: resumen de la biblioteca, aleatorio general y lo agregado recientemente.
final class HomeViewController: BaseViewController {
    private let titleLabel = UILabel()
    private let summaryCard = GlassView()
    private let summaryTitle = UILabel()
    private let summaryBody = UILabel()
    private let shuffleAll = PillButton(title: "Aleatorio de toda la biblioteca", height: 44)
    private let mixSection = UILabel()
    private let mixScroll = UIScrollView()
    private let mixRow = UIStackView()
    private var mixCards: [MixCard] = []
    private let statsLink = UIButton(type: .system)
    private let recentSection = UILabel()
    private let recentStack = UIStackView()
    private let deviceLabel = UILabel()
    private var recentLabels: [(UILabel, UILabel)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "MusicVox"
        titleLabel.font = Fonts.title(32)
        stack.addArrangedSubview(titleLabel)

        summaryTitle.font = Fonts.body(17, .semibold); summaryTitle.numberOfLines = 0
        summaryBody.font = Fonts.body(14); summaryBody.numberOfLines = 0
        let s = UIStackView(arrangedSubviews: [summaryTitle, summaryBody])
        s.axis = .vertical; s.spacing = 6
        s.translatesAutoresizingMaskIntoConstraints = false
        summaryCard.contentView.addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: summaryCard.contentView.leadingAnchor, constant: 16),
            s.trailingAnchor.constraint(equalTo: summaryCard.contentView.trailingAnchor, constant: -16),
            s.topAnchor.constraint(equalTo: summaryCard.contentView.topAnchor, constant: 14),
            s.bottomAnchor.constraint(equalTo: summaryCard.contentView.bottomAnchor, constant: -14)
        ])
        stack.addArrangedSubview(summaryCard)

        shuffleAll.isOn = true
        shuffleAll.addAction {
            let all = LibraryStore.shared.tracks
            guard !all.isEmpty else { return }
            PlayerEngine.shared.play(all, startAt: Int.random(in: 0..<all.count), shuffled: true)
        }
        stack.addArrangedSubview(shuffleAll)

        mixSection.text = "MEZCLAS PARA TI"
        mixSection.font = Fonts.body(13, .semibold)
        stack.setCustomSpacing(24, after: shuffleAll)
        stack.addArrangedSubview(mixSection)
        mixScroll.showsHorizontalScrollIndicator = false
        mixScroll.clipsToBounds = false
        mixRow.spacing = 14
        mixRow.alignment = .top
        mixRow.translatesAutoresizingMaskIntoConstraints = false
        mixScroll.addSubview(mixRow)
        NSLayoutConstraint.activate([
            mixRow.leadingAnchor.constraint(equalTo: mixScroll.contentLayoutGuide.leadingAnchor),
            mixRow.trailingAnchor.constraint(equalTo: mixScroll.contentLayoutGuide.trailingAnchor),
            mixRow.topAnchor.constraint(equalTo: mixScroll.contentLayoutGuide.topAnchor),
            mixRow.bottomAnchor.constraint(equalTo: mixScroll.contentLayoutGuide.bottomAnchor),
            mixRow.heightAnchor.constraint(equalTo: mixScroll.frameLayoutGuide.heightAnchor),
            mixScroll.heightAnchor.constraint(equalToConstant: 186)
        ])
        stack.addArrangedSubview(mixScroll)
        statsLink.setTitle("Ver tus estadísticas ›", for: .normal)
        statsLink.titleLabel?.font = Fonts.body(15, .semibold)
        statsLink.contentHorizontalAlignment = .leading
        statsLink.addAction { [weak self] in self?.navigationController?.pushViewController(StatsViewController(), animated: true) }
        stack.addArrangedSubview(statsLink)

        recentSection.text = "AGREGADAS RECIENTEMENTE"
        recentSection.font = Fonts.body(13, .semibold)
        stack.setCustomSpacing(24, after: statsLink)
        stack.addArrangedSubview(recentSection)
        recentStack.axis = .vertical
        recentStack.spacing = 2
        stack.addArrangedSubview(recentStack)

        deviceLabel.font = Fonts.body(11)
        deviceLabel.numberOfLines = 0
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let ram = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        deviceLabel.text = "MusicVox \(version) · \(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion) · \(String(format: "%.1f", ram)) GB" +
            (Settings.shared.lite ? " · modo ligero" : "")
        stack.setCustomSpacing(28, after: recentStack)
        stack.addArrangedSubview(deviceLabel)

        NotificationCenter.default.addObserver(self, selector: #selector(libraryChanged), name: LibraryStore.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(buildMixes), name: PlayStats.changed, object: nil)
        libraryChanged()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func buildMixes() {
        mixRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        mixCards.removeAll()
        let mixes = Mixes.all()
        mixSection.isHidden = mixes.isEmpty
        mixScroll.isHidden = mixes.isEmpty
        for m in mixes {
            let c = MixCard(m)
            c.addAction { [weak self] in
                let vc = TrackListViewController(title: m.name, subtitle: m.detail, tracks: m.tracks, numbered: false)
                self?.navigationController?.pushViewController(vc, animated: true)
            }
            mixCards.append(c)
            mixRow.addArrangedSubview(c)
        }
    }

    @objc private func libraryChanged() {
        let lib = LibraryStore.shared
        if lib.isLoading && lib.tracks.isEmpty {
            summaryTitle.text = "Leyendo tu música…"
            summaryBody.text = " "
        } else if lib.tracks.isEmpty {
            summaryTitle.text = "Tu biblioteca está vacía"
            summaryBody.text = lib.syncedDenied
                ? "MusicVox no tiene permiso para ver la música de iTunes. Actívalo en Ajustes › Privacidad › Medios y Apple Music. También puedes copiar archivos a la carpeta de MusicVox en la app Archivos."
                : "Sincroniza música desde Finder o iTunes, o copia archivos a la carpeta de MusicVox en la app Archivos."
        } else {
            summaryTitle.text = "\(lib.tracks.count) canciones · \(lib.albums.count) álbumes · \(lib.artists.count) artistas"
            summaryBody.text = "\(lib.syncedCount) sincronizadas desde iTunes y \(lib.fileCount) en archivos de la app."
        }
        shuffleAll.isHidden = lib.tracks.isEmpty
        if !lib.isLoading { buildMixes() }

        recentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        recentLabels.removeAll()
        let recent = Array(lib.tracks.sorted { $0.dateAdded > $1.dateAdded }.prefix(8))
        recentSection.isHidden = recent.isEmpty
        for (i, t) in recent.enumerated() {
            let art = ArtworkView(radius: 6)
            art.load(t, size: 44, fallback: t.album)
            let title = UILabel(), sub = UILabel()
            title.text = t.title; title.font = Fonts.body(15, .medium)
            sub.text = "\(t.artist) · \(t.album)"; sub.font = Fonts.body(12)
            recentLabels.append((title, sub))
            let texts = UIStackView(arrangedSubviews: [title, sub])
            texts.axis = .vertical; texts.spacing = 2
            let row = UIStackView(arrangedSubviews: [art, texts])
            row.spacing = 12; row.alignment = .center
            row.isLayoutMarginsRelativeArrangement = true
            row.layoutMargins = UIEdgeInsets(top: 5, left: 0, bottom: 5, right: 0)
            NSLayoutConstraint.activate([art.widthAnchor.constraint(equalToConstant: 44), art.heightAnchor.constraint(equalToConstant: 44)])
            let button = UIControl()
            row.isUserInteractionEnabled = false
            row.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: button.leadingAnchor), row.trailingAnchor.constraint(equalTo: button.trailingAnchor),
                row.topAnchor.constraint(equalTo: button.topAnchor), row.bottomAnchor.constraint(equalTo: button.bottomAnchor)
            ])
            button.addAction { PlayerEngine.shared.play(recent, startAt: i) }
            recentStack.addArrangedSubview(button)
        }
        applyTheme()
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        summaryTitle.textColor = theme.fg
        summaryBody.textColor = theme.fg2
        recentSection.textColor = theme.fg2
        mixSection.textColor = theme.fg2
        statsLink.tintColor = theme.accentText
        mixCards.forEach { $0.applyTheme() }
        deviceLabel.textColor = theme.fg3
        for (t, s) in recentLabels { t.textColor = theme.fg; s.textColor = theme.fg2 }
    }
}

/// Barra de pestañas translúcida sobre el fondo STG, con el mini reproductor encima.
final class MainTabBarController: UITabBarController {
    private let mini = MiniPlayerView()
    private var miniShown = false

    override var childForStatusBarStyle: UIViewController? { selectedViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        let home = GlassNavigationController(rootViewController: HomeViewController())
        let library = GlassNavigationController(rootViewController: LibraryViewController())
        let lists = GlassNavigationController(rootViewController: PlaylistsViewController())
        let settings = GlassNavigationController(rootViewController: SettingsViewController())
        home.tabBarItem = UITabBarItem(title: "Inicio", image: Icons.home, tag: 0)
        library.tabBarItem = UITabBarItem(title: "Biblioteca", image: Icons.library, tag: 1)
        lists.tabBarItem = UITabBarItem(title: "Listas", image: Icons.playlists, tag: 2)
        settings.tabBarItem = UITabBarItem(title: "Ajustes", image: Icons.settings, tag: 3)
        viewControllers = [home, library, lists, settings]
        selectedIndex = 1

        mini.translatesAutoresizingMaskIntoConstraints = false
        mini.isHidden = true
        view.addSubview(mini)
        NSLayoutConstraint.activate([
            mini.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),
            mini.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
            mini.bottomAnchor.constraint(equalTo: tabBar.topAnchor, constant: -6),
            mini.heightAnchor.constraint(equalToConstant: 60)
        ])
        mini.onOpen = { [weak self] in self?.openNowPlaying() }

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Settings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(playerChanged), name: PlayerEngine.changed, object: nil)
        applyTheme()
        LibraryStore.shared.reload()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func playerChanged() {
        let show = PlayerEngine.shared.current != nil
        guard show != miniShown else { return }
        miniShown = show
        mini.isHidden = !show
        viewControllers?.forEach { $0.additionalSafeAreaInsets.bottom = show ? 70 : 0 }
    }

    /// En iPhone, girar a horizontal abre el carrusel de portadas; volver a vertical lo cierra.
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        guard traitCollection.userInterfaceIdiom == .phone else { return }
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            guard let self = self else { return }
            var top: UIViewController = self
            while let p = top.presentedViewController { top = p }
            if size.width > size.height {
                if !(top is CoverFlowViewController) && !(top is UIAlertController) && !LibraryStore.shared.albums.isEmpty {
                    if top is UINavigationController, top !== self { return } // pantallas modales de ajustes
                    let vc = CoverFlowViewController()
                    vc.modalPresentationStyle = .fullScreen
                    vc.modalTransitionStyle = .crossDissolve
                    top.present(vc, animated: true)
                }
            } else if let cf = top as? CoverFlowViewController, !cf.showsClose {
                // Si estaba el reproductor horizontal, al girar a vertical abre la pantalla normal.
                let wasPlayer = cf.isShowingPlayer
                cf.dismiss(animated: !wasPlayer) { if wasPlayer { self.openNowPlaying() } }
            } else if top is UINavigationController, let cf = top.presentingViewController as? CoverFlowViewController, !cf.showsClose {
                // La cola abierta desde el carrusel: ciérrala y vuelve a vertical.
                if cf.isShowingPlayer { self.dismiss(animated: false) { self.openNowPlaying() } }
            }
        }
    }

    func openNowPlaying() {
        let vc = NowPlayingViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func applyTheme() {
        let theme = Theme.current
        tabBar.isTranslucent = true
        tabBar.barStyle = theme.dark ? .black : .default
        tabBar.tintColor = theme.accentText
        tabBar.unselectedItemTintColor = theme.fg2
        if Settings.shared.lite {
            tabBar.backgroundImage = UIImage()
            tabBar.backgroundColor = theme.glassSolid
        } else {
            tabBar.backgroundImage = nil
            tabBar.backgroundColor = nil
        }
        setNeedsStatusBarAppearanceUpdate()
    }
}
