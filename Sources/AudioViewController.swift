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
    private var speedPills: [(PillButton, Double)] = []
    private var sleepPills: [(PillButton, Int)] = []
    private var bandSliders: [UISlider] = []
    private var bandLabels: [UILabel] = []
    private let pitchSlider = UISlider()
    private let pitchValue = UILabel()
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

        let bands = UIStackView()
        bands.axis = .vertical; bands.spacing = 2
        for i in 0..<10 {
            let l = UILabel()
            l.text = EQPreset.labels[i]
            l.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            l.widthAnchor.constraint(equalToConstant: 34).isActive = true
            let sl = UISlider()
            sl.minimumValue = -12; sl.maximumValue = 12
            sl.minimumTrackTintColor = Theme.accent
            sl.addAction(for: .valueChanged) { [weak sl] in
                guard let sl = sl else { return }
                var g = AudioSettings.shared.presetID == "custom" ? AudioSettings.shared.customGains : AudioSettings.shared.currentGains
                g[i] = (sl.value * 2).rounded() / 2
                AudioSettings.shared.customGains = g
                if AudioSettings.shared.presetID != "custom" { AudioSettings.shared.presetID = "custom" }
            }
            bandSliders.append(sl); bandLabels.append(l)
            let row = UIStackView(arrangedSubviews: [l, sl])
            row.spacing = 10; row.alignment = .center
            bands.addArrangedSubview(row)
        }
        stack.addArrangedSubview(glassCard(bands, padding: UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)))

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
        stack.addArrangedSubview(section("Velocidad"))
        stack.addArrangedSubview(pillGrid([("0.75×", 0.75), ("0.9×", 0.9), ("Normal", 1.0), ("1.1×", 1.1), ("1.25×", 1.25), ("1.5×", 1.5)].map { (name, v) in
            let b = PillButton(title: name)
            b.addAction { AudioSettings.shared.speed = v }
            speedPills.append((b, v))
            return b
        }, columns: 3))
        stack.addArrangedSubview(section("Tono"))
        pitchSlider.minimumValue = -6; pitchSlider.maximumValue = 6
        pitchSlider.minimumTrackTintColor = Theme.accent
        pitchSlider.addAction(for: .valueChanged) { [weak self] in
            guard let s = self else { return }
            let v = Double(s.pitchSlider.value.rounded())
            if v != AudioSettings.shared.pitch { AudioSettings.shared.pitch = v }
        }
        pitchValue.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        pitchValue.widthAnchor.constraint(equalToConstant: 96).isActive = true
        let pitchRow = UIStackView(arrangedSubviews: [pitchSlider, pitchValue])
        pitchRow.spacing = 12; pitchRow.alignment = .center
        stack.addArrangedSubview(glassCard(pitchRow, padding: UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)))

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
        speedPills.forEach { $0.0.isOn = abs($0.1 - a.speed) < 0.01 }
        let gains = a.currentGains
        for (i, sl) in bandSliders.enumerated() {
            if !sl.isTracking { sl.value = gains[i] }
            sl.maximumTrackTintColor = theme.track
            sl.isEnabled = a.eqOn
        }
        bandLabels.forEach { $0.textColor = theme.fg2 }
        if !pitchSlider.isTracking { pitchSlider.value = Float(a.pitch) }
        pitchSlider.maximumTrackTintColor = theme.track
        let p = Int(a.pitch)
        pitchValue.text = p == 0 ? "Original" : (p > 0 ? "+\(p) semitonos" : "\(p) semitonos")
        if p == 1 || p == -1 { pitchValue.text = (p > 0 ? "+1" : "−1") + " semitono" }
        pitchValue.textColor = theme.fg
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
        let (r1, t1, d1) = menuRow("Volver a leer la biblioteca", "Si agregaste música y no aparece") { LibraryStore.shared.reload() }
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
        let l = UILabel()
        l.text = "  \(text)  "
        l.font = Fonts.body(14, .semibold)
        l.textColor = UIColor(hex: 0x0B0B0D)
        l.backgroundColor = Theme.accent
        l.layer.cornerRadius = 16
        l.clipsToBounds = true
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(l)
        NSLayoutConstraint.activate([
            l.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            l.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            l.heightAnchor.constraint(equalToConstant: 32)
        ])
        l.alpha = 0
        UIView.animate(withDuration: 0.2, animations: { l.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.6, options: [], animations: { l.alpha = 0 }) { _ in l.removeFromSuperview() }
        }
    }
}
