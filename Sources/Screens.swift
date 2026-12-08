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

/// Inicio: por ahora sirve para comprobar que la app abre bien en cada equipo.
final class HomeViewController: BaseViewController {
    private var titleLabel = UILabel()
    private var cards: [(UILabel, UILabel)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel = makeTitle("Inicio")
        stack.addArrangedSubview(titleLabel)
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let device = UIDevice.current
        let ram = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        let info: [(String, String)] = [
            ("MusicVox \(version)", "Primera compilación: fondo STG, cristal y temas. La biblioteca y el reproductor llegan en las siguientes versiones."),
            ("Este equipo", "\(device.model) · iOS \(device.systemVersion) · \(String(format: "%.1f", ram)) GB de RAM\nModo ligero: \(Settings.shared.lite ? "activado" : "desactivado")"),
            ("Prueba rápida", "Cambia el tema, la paleta y la animación en Ajustes, y gira el equipo: el fondo debe cubrir toda la pantalla.")
        ]
        for (t, b) in info {
            let (card, tl, bl) = makeInfoCard(title: t, body: b)
            stack.addArrangedSubview(card)
            cards.append((tl, bl))
        }
        applyTheme()
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        for (t, b) in cards { t.textColor = theme.fg; b.textColor = theme.fg2 }
    }
}

/// Biblioteca: lugar reservado hasta la siguiente versión.
final class LibraryViewController: BaseViewController {
    private var titleLabel = UILabel()
    private var labels: (UILabel, UILabel)?

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel = makeTitle("Biblioteca")
        stack.addArrangedSubview(titleLabel)
        let (card, t, b) = makeInfoCard(title: "En construcción",
                                        body: "Aquí se juntarán la música sincronizada desde iTunes o Finder y los archivos que pases a la app.")
        stack.addArrangedSubview(card)
        labels = (t, b)
        applyTheme()
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        labels?.0.textColor = theme.fg
        labels?.1.textColor = theme.fg2
    }
}

/// Barra de pestañas translúcida sobre el fondo STG.
final class MainTabBarController: UITabBarController {
    override var childForStatusBarStyle: UIViewController? { selectedViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        let home = HomeViewController(), library = LibraryViewController(), settings = AppearanceViewController()
        home.tabBarItem = UITabBarItem(title: "Inicio", image: Icons.home, tag: 0)
        library.tabBarItem = UITabBarItem(title: "Biblioteca", image: Icons.library, tag: 1)
        settings.tabBarItem = UITabBarItem(title: "Ajustes", image: Icons.settings, tag: 2)
        viewControllers = [home, library, settings]
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Settings.changed, object: nil)
        applyTheme()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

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
