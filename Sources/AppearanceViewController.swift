import UIKit

/// Ajustes › Apariencia: tema, fondo animado, modo reactivo, intensidad, paleta, animación y modo ligero.
final class AppearanceViewController: BaseViewController {
    private var titleLabel = UILabel()
    private var sectionLabels: [UILabel] = []
    private var rowTitles: [UILabel] = []
    private var rowSubtitles: [UILabel] = []
    private var themePills: [PillButton] = []
    private var levelPills: [(PillButton, Double)] = []
    private var palettePills: [(PillButton, STGPalette)] = []
    private var animationPills: [(PillButton, STGAnimation)] = []
    private var switches: [UISwitch] = []
    private var noteLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        let s = Settings.shared
        titleLabel = makeTitle("Apariencia")
        stack.addArrangedSubview(titleLabel)

        // Tema
        let themeRow = UIStackView()
        themeRow.axis = .horizontal; themeRow.spacing = 8; themeRow.distribution = .fillEqually
        for (name, dark) in [("Oscuro", true), ("Claro", false)] {
            let b = PillButton(title: name, height: 40)
            b.addAction { Settings.shared.dark = dark }
            themePills.append(b)
            themeRow.addArrangedSubview(b)
        }
        stack.addArrangedSubview(themeRow)

        // Interruptores
        let card = GlassView()
        let rows = UIStackView()
        rows.axis = .vertical; rows.spacing = 0
        rows.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 14),
            rows.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -14),
            rows.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 4),
            rows.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -4)
        ])
        rows.addArrangedSubview(backgroundRow())
        rows.addArrangedSubview(switchRow("Reactivo a la música", "Los graves mueven las luces grandes y los agudos encienden destellos chicos. Sin música, muestra un ritmo de ejemplo.", s.reactive) { Settings.shared.reactive = $0 })
        rows.addArrangedSubview(switchRow("Colores de la portada", "La animación toma los colores de la carátula que suena, en lugar de la paleta.", s.coverColors) { Settings.shared.coverColors = $0 })
        rows.addArrangedSubview(switchRow("Modo ligero", "Menos cuadros por segundo y cristal sin desenfoque. Recomendado en iPhone 6 y iPad mini 2.", s.lite) { Settings.shared.lite = $0 })
        stack.addArrangedSubview(card)

        // Intensidad
        stack.addArrangedSubview(section("Intensidad"))
        let levelRow = UIStackView()
        levelRow.axis = .horizontal; levelRow.spacing = 8; levelRow.distribution = .fillEqually
        for (name, value) in [("Baja", 0.4), ("Media", 0.7), ("Alta", 1.0)] {
            let b = PillButton(title: name)
            b.addAction { Settings.shared.level = value }
            levelPills.append((b, value))
            levelRow.addArrangedSubview(b)
        }
        stack.addArrangedSubview(levelRow)

        // Paleta
        stack.addArrangedSubview(section("Paleta"))
        stack.addArrangedSubview(grid(STGPalette.allCases.map { p in
            let b = PillButton(title: p.rawValue, height: 44)
            b.setImage(Self.swatch(p), for: .normal)
            b.imageEdgeInsets = UIEdgeInsets(top: 0, left: -4, bottom: 0, right: 4)
            b.titleLabel?.font = Fonts.body(11, .bold)
            b.addAction { Settings.shared.palette = p }
            palettePills.append((b, p))
            return b
        }))

        // Animación
        stack.addArrangedSubview(section("Animación"))
        stack.addArrangedSubview(grid(STGAnimation.allCases.map { a in
            let b = PillButton(title: a.title, height: 40)
            b.titleLabel?.font = Fonts.body(12, .bold)
            b.addAction { Settings.shared.animation = a }
            animationPills.append((b, a))
            return b
        }))

        noteLabel.text = "Los cambios se guardan solos y se aplican en toda la app."
        noteLabel.font = Fonts.body(12)
        noteLabel.numberOfLines = 0
        stack.addArrangedSubview(noteLabel)
        applyTheme()
    }

    override func applyTheme() {
        let theme = Theme.current, s = Settings.shared
        titleLabel.textColor = theme.fg
        sectionLabels.forEach { $0.textColor = theme.fg2 }
        rowTitles.forEach { $0.textColor = theme.fg }
        rowSubtitles.forEach { $0.textColor = theme.fg2 }
        noteLabel.textColor = theme.fg3
        themePills[0].isOn = s.dark
        themePills[1].isOn = !s.dark
        levelPills.forEach { $0.0.isOn = abs($0.1 - s.level) < 0.01 }
        palettePills.forEach { $0.0.isOn = $0.1 == s.palette }
        animationPills.forEach { $0.0.isOn = $0.1 == s.animation }
        modeButton.setTitle("\(s.backgroundMode.title) ▾", for: .normal)
        modeSubtitle.text = s.backgroundMode.detail
        switches[0].isOn = s.reactive
        switches[0].isEnabled = s.backgroundMode != .none
        switches[1].isOn = s.coverColors
        switches[1].isEnabled = s.backgroundMode == .animation
        switches[2].isOn = s.lite
    }

    private func section(_ text: String) -> UILabel {
        let l = makeSection(text)
        sectionLabels.append(l)
        return l
    }

    private let modeButton = PillButton(title: "Animación ▾", height: 34)
    private let modeSubtitle = UILabel()

    /// «Fondo» con menú desplegable: Nada / Animación / Portada.
    private func backgroundRow() -> UIView {
        let t = UILabel()
        t.text = "Fondo"; t.font = Fonts.body(16, .semibold)
        modeSubtitle.font = Fonts.body(12); modeSubtitle.numberOfLines = 0
        rowTitles.append(t); rowSubtitles.append(modeSubtitle)
        let texts = UIStackView(arrangedSubviews: [t, modeSubtitle])
        texts.axis = .vertical; texts.spacing = 2
        modeButton.setContentHuggingPriority(.required, for: .horizontal)
        modeButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        modeButton.addAction { [weak self] in self?.chooseBackground() }
        let row = UIStackView(arrangedSubviews: [texts, modeButton])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
        return row
    }

    private func chooseBackground() {
        let current = Settings.shared.backgroundMode
        let a = UIAlertController(title: "Fondo", message: nil, preferredStyle: .actionSheet)
        for m in BackgroundMode.allCases {
            a.addAction(UIAlertAction(title: (m == current ? "✓ " : "") + m.title, style: .default) { _ in Settings.shared.backgroundMode = m })
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = modeButton
        a.popoverPresentationController?.sourceRect = modeButton.bounds
        present(a, animated: true)
    }

    private func switchRow(_ title: String, _ subtitle: String, _ value: Bool, _ onChange: @escaping (Bool) -> Void) -> UIView {
        let t = UILabel(), st = UILabel()
        t.text = title; t.font = Fonts.body(16, .semibold)
        st.text = subtitle; st.font = Fonts.body(12); st.numberOfLines = 0
        rowTitles.append(t); rowSubtitles.append(st)
        let texts = UIStackView(arrangedSubviews: [t, st])
        texts.axis = .vertical; texts.spacing = 2
        let sw = UISwitch()
        sw.isOn = value
        sw.addAction(for: .valueChanged) { [weak sw] in onChange(sw?.isOn ?? false) }
        sw.setContentHuggingPriority(.required, for: .horizontal)
        switches.append(sw)
        let row = UIStackView(arrangedSubviews: [texts, sw])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
        return row
    }

    /// Cuadrícula de 4 columnas.
    private func grid(_ items: [UIView]) -> UIView {
        let v = UIStackView()
        v.axis = .vertical; v.spacing = 8
        var i = 0
        while i < items.count {
            let row = UIStackView()
            row.axis = .horizontal; row.spacing = 8; row.distribution = .fillEqually
            for j in 0..<4 {
                if i + j < items.count { row.addArrangedSubview(items[i + j]) } else { row.addArrangedSubview(UIView()) }
            }
            v.addArrangedSubview(row)
            i += 4
        }
        return v
    }

    /// Muestra de la paleta: pastilla con sus colores.
    static func swatch(_ p: STGPalette) -> UIImage {
        let size = CGSize(width: 14, height: 14)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [p.color(0.35).cgColor, p.color(0.7).cgColor, p.color(1).cgColor] as CFArray
            let path = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size))
            path.addClip()
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
        }.withRenderingMode(.alwaysOriginal)
    }
}

// MARK: - Acciones con closures (iOS 12 no tiene UIAction)

private final class ClosureTarget: NSObject {
    let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func fire() { handler() }
}

private var closureTargetsKey: UInt8 = 0

extension UIControl {
    func addAction(for events: UIControl.Event = .touchUpInside, _ handler: @escaping () -> Void) {
        let target = ClosureTarget(handler)
        addTarget(target, action: #selector(ClosureTarget.fire), for: events)
        var list = objc_getAssociatedObject(self, &closureTargetsKey) as? [ClosureTarget] ?? []
        list.append(target)
        objc_setAssociatedObject(self, &closureTargetsKey, list, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}
