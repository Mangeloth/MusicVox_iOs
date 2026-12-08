import UIKit

/// Mezclas automáticas a partir de la biblioteca y de lo que escuchas.
enum Mixes {
    struct Mix { let name: String; let detail: String; let tracks: [Track] }

    static func all() -> [Mix] {
        let lib = LibraryStore.shared.tracks
        guard !lib.isEmpty else { return [] }
        let s = PlayStats.shared
        var out: [Mix] = []
        let fav = lib.filter { s.plays($0.id) > 0 }.sorted { s.plays($0.id) > s.plays($1.id) }
        if fav.count >= 5 { out.append(Mix(name: "Tus favoritas", detail: "Lo que más escuchas", tracks: Array(fav.prefix(50)).shuffled())) }
        let month: TimeInterval = 30 * 86400
        let rediscover = lib.filter { t in s.plays(t.id) >= 2 && (s.lastPlayed(t.id).map { Date().timeIntervalSince($0) > month } ?? false) }
        if rediscover.count >= 5 { out.append(Mix(name: "Redescubre", detail: "Hace mucho que no suenan", tracks: Array(rediscover.shuffled().prefix(50)))) }
        let recent = lib.sorted { $0.dateAdded > $1.dateAdded }
        out.append(Mix(name: "Recién llegadas", detail: "Lo último que agregaste", tracks: Array(recent.prefix(40))))
        let unplayed = lib.filter { s.plays($0.id) == 0 }
        if unplayed.count >= 5 { out.append(Mix(name: "Joyas sin escuchar", detail: "Aún no les das play", tracks: Array(unplayed.shuffled().prefix(50)))) }
        // Mezcla del artista más escuchado
        var byArtist: [String: Int] = [:]
        for t in fav { byArtist[t.albumArtist, default: 0] += s.plays(t.id) }
        if let top = byArtist.max(by: { $0.value < $1.value })?.key {
            let list = lib.filter { $0.albumArtist == top }
            if list.count >= 3 { out.append(Mix(name: "Mezcla de \(top)", detail: "Tu artista más escuchado", tracks: list.shuffled())) }
        }
        // Por género, el más grande
        var byGenre: [String: [Track]] = [:]
        for t in lib where !t.genre.isEmpty { byGenre[t.genre, default: []].append(t) }
        if let g = byGenre.max(by: { $0.value.count < $1.value.count }), g.value.count >= 8 {
            out.append(Mix(name: g.key, detail: "Tu género principal", tracks: Array(g.value.shuffled().prefix(60))))
        }
        out.append(Mix(name: "Al azar", detail: "De toda tu biblioteca", tracks: Array(lib.shuffled().prefix(60))))
        return out
    }
}

/// Tarjeta de mezcla para el carrusel horizontal de Inicio.
final class MixCard: UIControl {
    private let art = UIImageView()
    private let name = UILabel()
    private let detail = UILabel()

    init(_ mix: Mixes.Mix) {
        super.init(frame: .zero)
        art.image = MixArt.image(mix.name, size: 140)
        art.layer.cornerRadius = 14
        art.clipsToBounds = true
        let label = UILabel()
        label.text = mix.name
        label.font = Fonts.body(17, .heavy)
        label.textColor = .white
        label.numberOfLines = 3
        label.translatesAutoresizingMaskIntoConstraints = false
        art.addSubview(label)
        name.text = "\(mix.tracks.count) canciones"
        name.font = Fonts.body(12, .semibold)
        detail.text = mix.detail
        detail.font = Fonts.body(11)
        let s = UIStackView(arrangedSubviews: [art, name, detail])
        s.axis = .vertical; s.spacing = 3
        s.setCustomSpacing(6, after: art)
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([
            art.widthAnchor.constraint(equalToConstant: 140), art.heightAnchor.constraint(equalToConstant: 140),
            label.leadingAnchor.constraint(equalTo: art.leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: art.trailingAnchor, constant: -10),
            label.bottomAnchor.constraint(equalTo: art.bottomAnchor, constant: -10),
            s.leadingAnchor.constraint(equalTo: leadingAnchor), s.trailingAnchor.constraint(equalTo: trailingAnchor),
            s.topAnchor.constraint(equalTo: topAnchor), s.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        applyTheme()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func applyTheme() {
        name.textColor = Theme.current.fg
        detail.textColor = Theme.current.fg2
    }
}

/// Estadísticas: tiempo escuchado, gráfica de 14 días y lo más escuchado.
final class StatsViewController: BaseViewController {
    private let titleLabel = UILabel()
    private var labels: [(UILabel, UIColor?)] = []
    private let content = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Estadísticas"
        titleLabel.font = Fonts.title(32)
        stack.addArrangedSubview(titleLabel)
        content.axis = .vertical
        content.spacing = 14
        stack.addArrangedSubview(content)
        NotificationCenter.default.addObserver(self, selector: #selector(build), name: PlayStats.changed, object: nil)
        build()
    }

    private func label(_ text: String, _ font: UIFont, _ color: UIColor? = nil, lines: Int = 1) -> UILabel {
        let l = UILabel()
        l.text = text; l.font = font; l.numberOfLines = lines
        labels.append((l, color))
        return l
    }

    private func minutesText(_ seconds: Double) -> String {
        let m = Int(seconds / 60)
        return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min"
    }

    @objc private func build() {
        content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        labels.removeAll()
        let s = PlayStats.shared
        let theme = Theme.current

        // Resumen
        let tiles = UIStackView()
        tiles.distribution = .fillEqually; tiles.spacing = 10
        for (name, secs) in [("Hoy", s.secondsSince(1)), ("7 días", s.secondsSince(7)), ("30 días", s.secondsSince(30))] {
            let v = UIStackView(arrangedSubviews: [label(name, Fonts.body(12, .semibold), theme.fg2), label(minutesText(secs), Fonts.body(18, .bold))])
            v.axis = .vertical; v.spacing = 2
            tiles.addArrangedSubview(glassCard(v, padding: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 8)))
        }
        content.addArrangedSubview(tiles)
        content.addArrangedSubview(label("En total: \(minutesText(s.totalSeconds)) de música con MusicVox.", Fonts.body(13), theme.fg2))

        // Gráfica 14 días
        content.addArrangedSubview(label("ÚLTIMOS 14 DÍAS", Fonts.body(13, .semibold), theme.fg2))
        let days = s.dailyMinutes(14)
        let maxM = max(days.map { $0.1 }.max() ?? 0, 1)
        let bars = UIStackView()
        bars.alignment = .bottom; bars.distribution = .fillEqually; bars.spacing = 5
        bars.heightAnchor.constraint(equalToConstant: 130).isActive = true
        let df = DateFormatter(); df.dateFormat = "EEEEE"; df.locale = Locale(identifier: "es_MX")
        for (d, m) in days {
            let bar = UIView()
            bar.backgroundColor = m > 0 ? Theme.accent : theme.track
            bar.layer.cornerRadius = 3
            bar.heightAnchor.constraint(equalToConstant: max(4, CGFloat(m / maxM) * 100)).isActive = true
            let day = label(df.string(from: d).uppercased(), Fonts.body(10, .semibold), theme.fg3)
            day.textAlignment = .center
            let col = UIStackView(arrangedSubviews: [bar, day])
            col.axis = .vertical; col.spacing = 4; col.alignment = .fill
            bars.addArrangedSubview(col)
        }
        content.addArrangedSubview(glassCard(bars, padding: UIEdgeInsets(top: 12, left: 12, bottom: 10, right: 12)))

        // Tops
        let entries = s.entries.filter { $0.value.plays > 0 }
        if entries.isEmpty {
            content.addArrangedSubview(label("Todavía no hay reproducciones. Una canción cuenta cuando suena al menos 30 segundos (o la mitad, si es corta).", Fonts.body(14), theme.fg2, lines: 0))
        } else {
            let topSongs = entries.sorted { $0.value.plays > $1.value.plays }.prefix(10)
            content.addArrangedSubview(topList("CANCIONES MÁS ESCUCHADAS", topSongs.map { e -> (String, String, Int, String?) in (e.value.title, e.value.artist, e.value.plays, e.key) }))
            var artists: [String: Int] = [:], albums: [String: (String, Int)] = [:]
            for e in entries.values {
                artists[e.artist, default: 0] += e.plays
                let k = e.album + "|" + e.artist
                albums[k] = (e.artist, (albums[k]?.1 ?? 0) + e.plays)
            }
            content.addArrangedSubview(topList("ARTISTAS", artists.sorted { $0.value > $1.value }.prefix(8).map { e -> (String, String, Int, String?) in (e.key, "", e.value, nil) }))
            content.addArrangedSubview(topList("ÁLBUMES", albums.sorted { $0.value.1 > $1.value.1 }.prefix(8).map { e -> (String, String, Int, String?) in
                (String(e.key.split(separator: "|").first ?? ""), e.value.0, e.value.1, nil)
            }))
        }

        let reset = PillButton(title: "Borrar estadísticas", height: 38)
        reset.addAction { [weak self] in
            let a = UIAlertController(title: "Borrar estadísticas", message: "Se pierden las reproducciones y los minutos guardados.", preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
            a.addAction(UIAlertAction(title: "Borrar", style: .destructive) { _ in PlayStats.shared.reset() })
            self?.present(a, animated: true)
        }
        content.addArrangedSubview(reset)
        applyTheme()
    }

    private func topList(_ title: String, _ rows: [(String, String, Int, String?)]) -> UIView {
        let theme = Theme.current
        let v = UIStackView()
        v.axis = .vertical; v.spacing = 6
        v.addArrangedSubview(label(title, Fonts.body(13, .semibold), theme.fg2))
        let list = UIStackView()
        list.axis = .vertical; list.spacing = 8
        for (i, r) in rows.enumerated() {
            let n = label("\(i + 1)", UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .bold), theme.accentText)
            n.widthAnchor.constraint(equalToConstant: 24).isActive = true
            let texts = UIStackView(arrangedSubviews: [label(r.0, Fonts.body(15, .semibold))])
            if !r.1.isEmpty { texts.addArrangedSubview(label(r.1, Fonts.body(12), theme.fg2)) }
            texts.axis = .vertical
            let plays = label("\(r.2)×", UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), theme.fg3)
            plays.setContentHuggingPriority(.required, for: .horizontal)
            let row = UIStackView(arrangedSubviews: [n, texts, plays])
            row.spacing = 10; row.alignment = .center
            if let id = r.3 {
                let c = UIControl()
                row.isUserInteractionEnabled = false
                row.translatesAutoresizingMaskIntoConstraints = false
                c.addSubview(row)
                NSLayoutConstraint.activate([
                    row.leadingAnchor.constraint(equalTo: c.leadingAnchor), row.trailingAnchor.constraint(equalTo: c.trailingAnchor),
                    row.topAnchor.constraint(equalTo: c.topAnchor), row.bottomAnchor.constraint(equalTo: c.bottomAnchor)
                ])
                c.addAction { if let t = LibraryStore.shared.track(id: id) { PlayerEngine.shared.play([t]) } }
                list.addArrangedSubview(c)
            } else {
                list.addArrangedSubview(row)
            }
        }
        v.addArrangedSubview(glassCard(list, padding: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)))
        return v
    }

    override func applyTheme() {
        titleLabel.textColor = Theme.current.fg
        for (l, c) in labels { l.textColor = c ?? Theme.current.fg }
    }

    override func themeChanged() {
        super.themeChanged()
        build()
    }
}
