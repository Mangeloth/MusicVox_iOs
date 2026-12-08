import UIKit

/// Ajustes › Audio: ecualizador, fundido, volumen parejo, velocidad, tono y temporizador.
final class AudioViewController: BaseViewController {
    private let titleLabel = UILabel()
    private var sections: [UILabel] = []
    private var rowTitles: [UILabel] = []
    private var rowSubs: [UILabel] = []
    private var eqSwitch: UISwitch?
    private var normSwitch: UISwitch?
    private var presetPills: [(PillButton, String)] = []
    private var fadePills: [(PillButton, Double)] = []
    private var sleepPills: [(PillButton, Int)] = []
    private let eqGraph = EQGraphView()
    private let eqTop = UILabel(), eqPreset = UILabel(), eqBottom = UILabel()
    private let speedValue = UILabel()
    private let pitchValue = UILabel()
    private var stepButtons: [UIButton] = []
    private let note = UILabel()
    private let sleepStatus = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        let a = AudioSettings.shared
        titleLabel.text = "Audio"
        titleLabel.font = Fonts.title(32)
        stack.addArrangedSubview(titleLabel)

        // Ecualizador
        stack.addArrangedSubview(section("Ecualizador"))
        let (eqRow, t1, s1, sw1) = toggleRow("Ecualizador", "10 bandas. Elige un preset o arma el tuyo en «Personal».", a.eqOn) { AudioSettings.shared.eqOn = $0 }
        rowTitles.append(t1); rowSubs.append(s1); eqSwitch = sw1
        stack.addArrangedSubview(glassCard(eqRow))
        stack.addArrangedSubview(pillGrid(EQPreset.all.map { p in
            let b = PillButton(title: p.name, height: 36)
            b.titleLabel?.font = Fonts.body(12, .semibold)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.addAction {
                if p.id == "custom" && AudioSettings.shared.presetID != "custom" {
                    // «Personal» arranca desde el preset que estaba sonando.
                    AudioSettings.shared.customGains = AudioSettings.shared.currentGains
                }
                AudioSettings.shared.presetID = p.id
                AudioSettings.shared.eqOn = true
            }
            presetPills.append((b, p.id))
            return b
        }, columns: 3))

        eqGraph.onChange = { i, v in
            var g = AudioSettings.shared.presetID == "custom" ? AudioSettings.shared.customGains : AudioSettings.shared.currentGains
            g[i] = v
            AudioSettings.shared.customGains = g
            if AudioSettings.shared.presetID != "custom" { AudioSettings.shared.presetID = "custom" }
        }
        eqTop.font = Fonts.body(12); eqPreset.font = Fonts.body(12, .semibold); eqPreset.textAlignment = .right
        eqBottom.font = Fonts.body(11)
        let eqHead = UIStackView(arrangedSubviews: [eqTop, eqPreset]); eqHead.distribution = .fillEqually
        eqGraph.heightAnchor.constraint(equalToConstant: 196).isActive = true
        let eqCol = UIStackView(arrangedSubviews: [eqHead, eqGraph, eqBottom]); eqCol.axis = .vertical; eqCol.spacing = 6
        eqTop.text = "+12 dB"; eqBottom.text = "−12 dB · arrastra cada barra para armar «Personal»"
        stack.addArrangedSubview(glassCard(eqCol, padding: UIEdgeInsets(top: 14, left: 12, bottom: 10, right: 12)))

        // Transiciones
        stack.addArrangedSubview(section("Entre canciones"))
        stack.addArrangedSubview(pillGrid([("Sin pausas", 0.0), ("2 s", 2), ("4 s", 4), ("6 s", 6), ("8 s", 8), ("12 s", 12)].map { (name, v) in
            let b = PillButton(title: name)
            b.addAction { AudioSettings.shared.crossfade = v }
            fadePills.append((b, v))
            return b
        }, columns: 3))
        let (normRow, t2, s2, sw2) = toggleRow("Volumen parejo", "Iguala el volumen entre canciones y álbumes. Se mide cada canción la primera vez que suena.", a.normalize) { AudioSettings.shared.normalize = $0 }
        rowTitles.append(t2); rowSubs.append(s2); normSwitch = sw2
        stack.addArrangedSubview(glassCard(normRow))

        // Velocidad y tono
        stack.addArrangedSubview(section("Velocidad y tono"))
        let speedRow = stepperRow("Velocidad", "Sin cambiar el tono", speedValue, minus: {
            AudioSettings.shared.speed = max(0.5, ((AudioSettings.shared.speed - 0.05) * 100).rounded() / 100)
        }, plus: {
            AudioSettings.shared.speed = min(2.0, ((AudioSettings.shared.speed + 0.05) * 100).rounded() / 100)
        })
        let pitchRow = stepperRow("Tono", "Medios tonos, sin cambiar la velocidad", pitchValue, minus: {
            AudioSettings.shared.pitch = max(-6, AudioSettings.shared.pitch - 1)
        }, plus: {
            AudioSettings.shared.pitch = min(6, AudioSettings.shared.pitch + 1)
        })
        let reset = PillButton(title: "Volver a normal", height: 32)
        reset.addAction { AudioSettings.shared.speed = 1; AudioSettings.shared.pitch = 0 }
        let resetRow = UIStackView(arrangedSubviews: [UIView(), reset])
        let sp = UIStackView(arrangedSubviews: [speedRow, pitchRow, resetRow]); sp.axis = .vertical; sp.spacing = 12
        stack.addArrangedSubview(glassCard(sp, padding: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)))

        // Temporizador
        stack.addArrangedSubview(section("Temporizador para dormir"))
        stack.addArrangedSubview(pillGrid([("Apagado", 0), ("15 min", 15), ("30 min", 30), ("45 min", 45), ("1 h", 60), ("Fin de canción", -1)].map { (name, v) in
            let b = PillButton(title: name)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.addAction {
                if v == -1 { PlayerEngine.shared.setSleepAtTrackEnd() }
                else { PlayerEngine.shared.setSleepTimer(minutes: v == 0 ? nil : v) }
            }
            sleepPills.append((b, v))
            return b
        }, columns: 3))
        sleepStatus.font = Fonts.body(12)
        stack.addArrangedSubview(sleepStatus)

        note.text = "Las canciones de iTunes con protección (DRM) las toca el reproductor del sistema y no pasan por estos ajustes."
        note.font = Fonts.body(12); note.numberOfLines = 0
        stack.setCustomSpacing(20, after: sleepStatus)
        stack.addArrangedSubview(note)

        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: AudioSettings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: PlayerEngine.changed, object: nil)
        refresh()
    }

    private func section(_ text: String) -> UILabel {
        let l = makeSection(text)
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last ?? titleLabel)
        sections.append(l)
        return l
    }

    private func stepperRow(_ title: String, _ sub: String, _ value: UILabel, minus: @escaping () -> Void, plus: @escaping () -> Void) -> UIView {
        let t = UILabel(); t.text = title; t.font = Fonts.body(15, .semibold)
        let st = UILabel(); st.text = sub; st.font = Fonts.body(12); st.numberOfLines = 0
        rowTitles.append(t); rowSubs.append(st)
        let texts = UIStackView(arrangedSubviews: [t, st]); texts.axis = .vertical; texts.spacing = 2
        func btn(_ s: String, _ act: @escaping () -> Void) -> UIButton {
            let b = UIButton(type: .system)
            b.setTitle(s, for: .normal)
            b.titleLabel?.font = Fonts.body(20, .medium)
            b.layer.cornerRadius = 10
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 44).isActive = true
            b.heightAnchor.constraint(equalToConstant: 36).isActive = true
            b.addAction(act)
            stepButtons.append(b)
            return b
        }
        value.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        value.textAlignment = .center
        value.widthAnchor.constraint(equalToConstant: 58).isActive = true
        let ctl = UIStackView(arrangedSubviews: [btn("−", minus), value, btn("+", plus)])
        ctl.spacing = 6; ctl.alignment = .center
        ctl.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [texts, ctl]); row.spacing = 10; row.alignment = .center
        return row
    }

    @objc private func refresh() { applyTheme() }

    override func applyTheme() {
        let theme = Theme.current, a = AudioSettings.shared
        titleLabel.textColor = theme.fg
        sections.forEach { $0.textColor = theme.fg2 }
        rowTitles.forEach { $0.textColor = theme.fg }
        rowSubs.forEach { $0.textColor = theme.fg2 }
        eqSwitch?.isOn = a.eqOn
        normSwitch?.isOn = a.normalize
        presetPills.forEach { $0.0.isOn = a.eqOn && $0.1 == a.presetID }
        fadePills.forEach { $0.0.isOn = abs($0.1 - a.crossfade) < 0.01 }
        eqGraph.gains = a.currentGains
        eqGraph.isEnabled = a.eqOn
        eqGraph.alpha = a.eqOn ? 1 : 0.45
        eqTop.textColor = theme.fg2; eqBottom.textColor = theme.fg3
        eqPreset.text = a.eqOn ? (EQPreset.all.first { $0.id == a.presetID }?.name ?? "") : "Apagado"
        eqPreset.textColor = theme.accentText
        speedValue.text = abs(a.speed - 1) < 0.001 ? "1×" : String(format: "%.2f×", a.speed)
        speedValue.textColor = theme.fg
        let p = Int(a.pitch)
        pitchValue.text = p == 0 ? "0" : (p > 0 ? "+\(p)" : "−\(-p)")
        pitchValue.textColor = theme.fg
        stepButtons.forEach { $0.backgroundColor = theme.glass2; $0.tintColor = theme.fg }
        let pl = PlayerEngine.shared
        let sleepValue = pl.sleepAtTrackEnd ? -1 : (pl.sleepDate == nil ? 0 : -2)
        sleepPills.forEach { $0.0.isOn = $0.1 == sleepValue }
        if let d = pl.sleepDate {
            let f = DateFormatter(); f.timeStyle = .short
            sleepStatus.text = "La música se pausará a las \(f.string(from: d))."
        } else if pl.sleepAtTrackEnd {
            sleepStatus.text = "La música se pausará al terminar la canción actual."
        } else {
            sleepStatus.text = " "
        }
        sleepStatus.textColor = theme.accentText
        note.textColor = theme.fg3
    }
}

/// Ajustes: menú con Apariencia, Audio, Metadatos, Estadísticas y mantenimiento.
final class SettingsViewController: BaseViewController {
    private let titleLabel = UILabel()
    private var titles: [UILabel] = []
    private var details: [UILabel] = []
    private let footer = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Ajustes"
        titleLabel.font = Fonts.title(32)
        stack.addArrangedSubview(titleLabel)
        let items: [(String, String, () -> UIViewController)] = [
            ("Apariencia", "Tema, fondo animado, paleta y modo ligero", { AppearanceViewController() }),
            ("Audio", "Ecualizador, fundido, volumen parejo, velocidad y temporizador", { AudioViewController() }),
            ("Completar biblioteca", "Buscar carátulas y datos faltantes en internet", { BulkMetadataViewController() }),
            ("Música en la nube", "Dropbox, Google Drive, OneDrive y WebDAV (Nextcloud, discos en red)", { CloudViewController() }),
            ("Fuentes de carátulas", "Deezer, iTunes, MusicBrainz, Discogs y Last.fm", { CoverSourcesViewController() }),
            ("Estadísticas", "Lo que más escuchas y cuánto tiempo", { StatsViewController() })
        ]
        let list = UIStackView()
        list.axis = .vertical
        for (t, d, make) in items {
            let (row, tl, dl) = menuRow(t, d) { [weak self] in self?.navigationController?.pushViewController(make(), animated: true) }
            titles.append(tl); details.append(dl)
            list.addArrangedSubview(row)
        }
        stack.addArrangedSubview(glassCard(list, padding: UIEdgeInsets(top: 2, left: 16, bottom: 2, right: 12)))

        let maint = UIStackView()
        maint.axis = .vertical
        let (r0, t0, d0) = menuRow("Importar canciones", "Desde Archivos, iCloud Drive o USB") { [weak self] in if let s = self { MusicImporter.shared.present(from: s) } }
        titles.append(t0); details.append(d0)
        maint.addArrangedSubview(r0)
        let (r1, t1, d1) = menuRow("Volver a leer la biblioteca", "Si agregaste música y no aparece") { [weak self] in
            let lib = LibraryStore.shared
            let before = Set(lib.tracks.map { $0.id })
            self?.toast("Leyendo tu biblioteca…")
            // Relee todo desde cero, también los archivos ya conocidos.
            lib.invalidateFileCache()
            lib.reload {
                let after = Set(lib.tracks.map { $0.id })
                let added = after.subtracting(before).count, removed = before.subtracting(after).count
                var msg = "Listo: \(after.count) canciones"
                if added > 0 { msg += " · \(added) nuevas" }
                if removed > 0 { msg += " · \(removed) ya no están" }
                if added == 0 && removed == 0 { msg += " · sin cambios" }
                if lib.syncedDenied { msg += ". Falta el permiso de Música en Ajustes de iOS." }
                self?.toast(msg)
            }
        }
        let (r2, t2, d2) = menuRow("Borrar caché de audio", "Copias temporales de canciones de iTunes") { [weak self] in
            AudioFileResolver.shared.clearCache()
            self?.toast("Caché borrada")
        }
        titles += [t1, t2]; details += [d1, d2]
        maint.addArrangedSubview(r1); maint.addArrangedSubview(r2)
        stack.setCustomSpacing(24, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(glassCard(maint, padding: UIEdgeInsets(top: 2, left: 16, bottom: 2, right: 12)))

        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        footer.text = "MusicVox \(version) · Mike's Customs · STG"
        footer.font = Fonts.body(12)
        footer.textAlignment = .center
        stack.setCustomSpacing(24, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(footer)
        applyTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        titles.forEach { $0.textColor = theme.fg }
        details.forEach { $0.textColor = theme.fg2 }
        footer.textColor = theme.fg3
    }
}

extension UIViewController {
    /// Aviso breve en la parte baja de la pantalla.
    func toast(_ text: String) {
        // Un aviso a la vez: el nuevo reemplaza al anterior.
        view.subviews.filter { $0.tag == 9191 }.forEach { $0.removeFromSuperview() }
        let box = UIView()
        box.tag = 9191
        box.backgroundColor = Theme.accent
        box.layer.cornerRadius = 16
        box.translatesAutoresizingMaskIntoConstraints = false
        let l = UILabel()
        l.text = text
        l.font = Fonts.body(14, .semibold)
        l.textColor = UIColor(hex: 0x0B0B0D)
        l.numberOfLines = 0
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(l)
        view.addSubview(box)
        NSLayoutConstraint.activate([
            l.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            l.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            l.topAnchor.constraint(equalTo: box.topAnchor, constant: 7),
            l.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -7),
            box.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            box.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            box.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        ])
        box.alpha = 0
        let wait = min(1.6 + Double(text.count) * 0.03, 4.5)
        UIView.animate(withDuration: 0.2, animations: { box.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.3, delay: wait, options: [], animations: { box.alpha = 0 }) { _ in box.removeFromSuperview() }
        }
    }
}

/// Ecualizador de 10 barras verticales, como en la maqueta: relleno desde el centro (0 dB) y perilla arrastrable.
final class EQGraphView: UIControl {
    var gains: [Float] = Array(repeating: 0, count: 10) { didSet { if active == nil { setNeedsLayout() } } }
    var onChange: ((Int, Float) -> Void)?
    private var tracks: [CALayer] = [], fills: [CALayer] = [], knobs: [CALayer] = [], zero = CALayer()
    private var labels: [UILabel] = []
    private var active: Int?
    private let labelH: CGFloat = 16

    override init(frame: CGRect) {
        super.init(frame: frame)
        zero.backgroundColor = UIColor(white: 0.5, alpha: 0.35).cgColor
        layer.addSublayer(zero)
        for i in 0..<10 {
            let t = CALayer(); t.cornerRadius = 2
            let f = CALayer(); f.cornerRadius = 3; f.backgroundColor = Theme.accent.cgColor
            let k = CALayer(); k.cornerRadius = 9
            k.shadowColor = UIColor.black.cgColor; k.shadowOpacity = 0.25; k.shadowRadius = 2; k.shadowOffset = CGSize(width: 0, height: 1)
            for l in [t, f, k] { layer.addSublayer(l) }
            tracks.append(t); fills.append(f); knobs.append(k)
            let lb = UILabel(); lb.text = EQPreset.labels[i]; lb.font = Fonts.body(10); lb.textAlignment = .center
            addSubview(lb); labels.append(lb)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(themed), name: Settings.changed, object: nil)
        themed()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func themed() {
        let theme = Theme.current
        tracks.forEach { $0.backgroundColor = theme.track.cgColor }
        knobs.forEach { $0.backgroundColor = theme.fg.cgColor }
        labels.forEach { $0.textColor = theme.fg2 }
    }

    private var area: CGRect { CGRect(x: 0, y: 9, width: bounds.width, height: bounds.height - labelH - 18) }
    private func x(_ i: Int) -> CGFloat { bounds.width * (CGFloat(i) + 0.5) / 10 }
    private func y(_ g: Float) -> CGFloat { area.midY - CGFloat(g / 12) * area.height / 2 }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let a = area
        zero.frame = CGRect(x: 4, y: a.midY, width: bounds.width - 8, height: 1 / UIScreen.main.scale)
        for i in 0..<10 {
            let cx = x(i), ky = y(gains[i])
            tracks[i].frame = CGRect(x: cx - 2, y: a.minY, width: 4, height: a.height)
            fills[i].frame = CGRect(x: cx - 3, y: min(ky, a.midY), width: 6, height: abs(ky - a.midY))
            knobs[i].frame = CGRect(x: cx - 9, y: ky - 9, width: 18, height: 18)
            labels[i].frame = CGRect(x: cx - 18, y: bounds.height - labelH, width: 36, height: labelH)
        }
        CATransaction.commit()
    }

    private func gain(at p: CGPoint) -> Float {
        let a = area
        let v = Float((a.midY - p.y) / (a.height / 2)) * 12
        return (max(-12, min(12, v)) * 2).rounded() / 2
    }

    // Gestos propios: así arrastrar una barra no mueve la pantalla hacia arriba o abajo.
    private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(handle(_:)))
    private lazy var tap = UITapGestureRecognizer(target: self, action: #selector(handle(_:)))
    private var linked = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if gestureRecognizers?.contains(pan) != true { addGestureRecognizer(pan); addGestureRecognizer(tap) }
        guard !linked, window != nil else { return }
        var v = superview
        while let s = v, !(s is UIScrollView) { v = s.superview }
        if let scroll = v as? UIScrollView { scroll.panGestureRecognizer.require(toFail: pan); linked = true }
    }

    @objc private func handle(_ g: UIGestureRecognizer) {
        guard isEnabled else { return }
        let p = g.location(in: self)
        if g.state == .began || g === tap { active = max(0, min(9, Int(p.x / (bounds.width / 10)))) }
        guard let i = active else { return }
        let v = gain(at: p)
        if v != gains[i] {
            gains[i] = v
            setNeedsLayout(); layoutIfNeeded()
            onChange?(i, v)
        }
        if g === tap || g.state == .ended || g.state == .cancelled || g.state == .failed { active = nil }
    }
}
