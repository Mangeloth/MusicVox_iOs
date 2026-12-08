import UIKit

/// Datos y carátula de un álbum: búsqueda en internet, edición a mano, carátula desde Fotos y restaurar.
final class AlbumMetadataViewController: BaseViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UITextFieldDelegate {
    private let tracks: [Track]
    private let titleLabel = UILabel()
    private let art = ArtworkView(radius: 12)
    private let current = UILabel()
    private let note = UILabel()
    private let albumField = UITextField()
    private let artistField = UITextField()
    private let yearField = UITextField()
    private let genreField = UITextField()
    private let searchButton = PillButton(title: "Buscar en internet", height: 42)
    private let resultsStack = UIStackView()
    private let status = UILabel()
    private var sectionLabels: [UILabel] = []
    private var resultLabels: [(UILabel, UILabel)] = []
    private var fieldLabels: [UILabel] = []
    private var rowLabels: [(UILabel, UILabel)] = []

    init(tracks: [Track]) {
        self.tracks = tracks
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Datos del álbum"
        titleLabel.font = Fonts.title(28)
        stack.addArrangedSubview(titleLabel)

        art.widthAnchor.constraint(equalToConstant: 96).isActive = true
        art.heightAnchor.constraint(equalToConstant: 96).isActive = true
        current.numberOfLines = 0
        current.font = Fonts.body(14)
        let head = UIStackView(arrangedSubviews: [art, current])
        head.spacing = 14; head.alignment = .center
        stack.addArrangedSubview(head)

        note.numberOfLines = 0
        note.font = Fonts.body(12)
        note.text = tracks.contains { $0.isSynced }
            ? "Es música de iTunes: los cambios solo se ven en MusicVox. Tu biblioteca y tus otros equipos no se tocan."
            : "Los cambios se guardan en MusicVox, no dentro de los archivos. Puedes restaurarlos cuando quieras."
        stack.addArrangedSubview(note)

        // Campos
        stack.addArrangedSubview(section("Datos"))
        let rep = tracks.first
        let fields = UIStackView()
        fields.axis = .vertical; fields.spacing = 8
        for (label, field, value, keyboard) in [("Álbum", albumField, rep?.album ?? "", UIKeyboardType.default),
                                                ("Artista", artistField, rep?.albumArtist ?? "", .default),
                                                ("Año", yearField, (rep?.year ?? 0) > 0 ? "\(rep!.year)" : "", .numberPad),
                                                ("Género", genreField, rep?.genre ?? "", .default)] {
            let l = UILabel()
            l.text = label; l.font = Fonts.body(12, .semibold)
            l.widthAnchor.constraint(equalToConstant: 62).isActive = true
            fieldLabels.append(l)
            field.text = value
            field.font = Fonts.body(16)
            field.keyboardType = keyboard
            field.clearButtonMode = .whileEditing
            field.returnKeyType = .done
            field.delegate = self
            let row = UIStackView(arrangedSubviews: [l, field])
            row.spacing = 8; row.alignment = .center
            row.heightAnchor.constraint(equalToConstant: 36).isActive = true
            fields.addArrangedSubview(row)
        }
        stack.addArrangedSubview(glassCard(fields, padding: UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 10)))
        let save = PillButton(title: "Guardar cambios", height: 40)
        save.addAction { [weak self] in self?.saveManual() }
        stack.addArrangedSubview(save)

        // Internet
        stack.addArrangedSubview(section("Buscar carátula y datos"))
        searchButton.isOn = true
        searchButton.addAction { [weak self] in self?.search() }
        stack.addArrangedSubview(searchButton)
        status.font = Fonts.body(13)
        status.numberOfLines = 0
        stack.addArrangedSubview(status)
        resultsStack.axis = .vertical
        resultsStack.spacing = 8
        stack.addArrangedSubview(resultsStack)

        // Otras acciones
        stack.addArrangedSubview(section("Más"))
        let more = UIStackView()
        more.axis = .vertical
        let (r1, a1, b1) = menuRow("Carátula desde Fotos", "Elige una imagen de tu carrete") { [weak self] in self?.pickPhoto() }
        let (r2, a2, b2) = menuRow("Restaurar originales", "Quita todo lo que MusicVox cambió en este álbum") { [weak self] in self?.confirmRestore() }
        rowLabels = [(a1, b1), (a2, b2)]
        more.addArrangedSubview(r1); more.addArrangedSubview(r2)
        stack.addArrangedSubview(glassCard(more, padding: UIEdgeInsets(top: 2, left: 16, bottom: 2, right: 12)))

        refreshHeader()
        applyTheme()
    }

    private func section(_ text: String) -> UILabel {
        let l = makeSection(text)
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(22, after: last) }
        sectionLabels.append(l)
        return l
    }

    private func refreshHeader() {
        let rep = tracks.first
        art.load(rep, size: 96, fallback: rep?.album ?? "♪")
        var lines = ["\(rep?.album ?? "")", rep?.albumArtist ?? ""]
        var extra: [String] = []
        if let y = rep?.year, y > 0 { extra.append("\(y)") }
        if let g = rep?.genre, !g.isEmpty { extra.append(g) }
        extra.append("\(tracks.count) canciones")
        lines.append(extra.joined(separator: " · "))
        current.text = lines.joined(separator: "\n")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }

    private func saveManual() {
        view.endEditing(true)
        let album = albumField.text?.nonEmpty, artist = artistField.text?.nonEmpty
        let year = Int(yearField.text ?? ""), genre = genreField.text?.nonEmpty
        MetadataStore.shared.update(tracks) { o, _ in
            if let v = album { o.album = v }
            if let v = artist { o.albumArtist = v }
            if let v = year { o.year = v }
            if let v = genre { o.genre = v }
        }
        LibraryStore.shared.regroup()
        refreshHeader()
        toast("Guardado")
    }

    private func search() {
        view.endEditing(true)
        status.text = "Buscando en Deezer e iTunes…"
        resultsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resultLabels.removeAll()
        MetaSearch.searchAlbums(album: albumField.text ?? "", artist: artistField.text ?? "") { [weak self] results in
            guard let self = self else { return }
            self.status.text = results.isEmpty ? "Sin resultados. Prueba corregir el nombre del álbum o del artista." : "Toca el que corresponda:"
            for c in results.prefix(12) { self.resultsStack.addArrangedSubview(self.resultRow(c)) }
            self.applyTheme()
        }
    }

    private func resultRow(_ c: AlbumCandidate) -> UIView {
        let thumb = UIImageView()
        thumb.layer.cornerRadius = 8; thumb.clipsToBounds = true
        thumb.backgroundColor = Theme.current.glass2
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 60).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 60).isActive = true
        if let u = c.thumbURL { MetaSearch.image(u) { thumb.image = $0 } }
        let t = UILabel(), d = UILabel()
        t.text = c.title; t.font = Fonts.body(15, .semibold); t.numberOfLines = 2
        var info = [c.artist]
        if c.year > 0 { info.append("\(c.year)") }
        if c.trackCount > 0 { info.append("\(c.trackCount) canciones") }
        info.append(c.source.rawValue)
        d.text = info.joined(separator: " · "); d.font = Fonts.body(12); d.numberOfLines = 2
        resultLabels.append((t, d))
        let texts = UIStackView(arrangedSubviews: [t, d])
        texts.axis = .vertical; texts.spacing = 2
        let row = UIStackView(arrangedSubviews: [thumb, texts])
        row.spacing = 12; row.alignment = .center
        row.isUserInteractionEnabled = false
        let control = UIControl()
        row.translatesAutoresizingMaskIntoConstraints = false
        control.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: control.leadingAnchor), row.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            row.topAnchor.constraint(equalTo: control.topAnchor, constant: 8), row.bottomAnchor.constraint(equalTo: control.bottomAnchor, constant: -8)
        ])
        control.addAction { [weak self] in self?.confirm(c) }
        return glassCard(control, padding: UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10))
    }

    private func confirm(_ c: AlbumCandidate) {
        let a = UIAlertController(title: c.title, message: "Se usará la carátula, el nombre del álbum y del artista, el año y el género de \(c.source.rawValue). Los números de pista solo se agregan donde falten.", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.addAction(UIAlertAction(title: "Aplicar", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.status.text = "Descargando carátula…"
            MetaSearch.apply(c, to: self.tracks) { _ in
                self.status.text = "Listo."
                self.albumField.text = self.tracks.first?.album
                self.artistField.text = self.tracks.first?.albumArtist
                self.yearField.text = (self.tracks.first?.year ?? 0) > 0 ? "\(self.tracks.first!.year)" : ""
                self.genreField.text = self.tracks.first?.genre
                self.refreshHeader()
                self.toast("Álbum actualizado")
            }
        })
        present(a, animated: true)
    }

    private func pickPhoto() {
        let p = UIImagePickerController()
        p.sourceType = .photoLibrary
        p.delegate = self
        present(p, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let img = info[.originalImage] as? UIImage else { return }
        MetadataStore.shared.setCover(img, for: tracks)
        LibraryStore.shared.regroup()
        refreshHeader()
        toast("Carátula guardada")
    }

    private func confirmRestore() {
        let a = UIAlertController(title: "Restaurar originales", message: "Se quitan la carátula y los datos que MusicVox agregó a este álbum.", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.addAction(UIAlertAction(title: "Restaurar", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            MetadataStore.shared.restore(self.tracks)
            self.navigationController?.popViewController(animated: true)
        })
        present(a, animated: true)
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        current.textColor = theme.fg
        note.textColor = theme.fg3
        status.textColor = theme.fg2
        sectionLabels.forEach { $0.textColor = theme.fg2 }
        fieldLabels.forEach { $0.textColor = theme.fg2 }
        for f in [albumField, artistField, yearField, genreField] {
            f.textColor = theme.fg
            f.keyboardAppearance = theme.dark ? .dark : .light
        }
        for (a, b) in resultLabels + rowLabels { a.textColor = theme.fg; b.textColor = theme.fg2 }
    }
}

/// Completar biblioteca: busca carátula y datos para muchos álbumes de una vez.
final class BulkMetadataViewController: BaseViewController {
    private enum Outcome { case applied, review, none }

    private let titleLabel = UILabel()
    private let intro = UILabel()
    private let progressBar = UIProgressView(progressViewStyle: .default)
    private let status = UILabel()
    private let startButton = PillButton(title: "Empezar", height: 44)
    private let log = UIStackView()
    private var includeSynced = false
    private var onlyMissing = true
    private var running = false
    private var cancelled = false
    private var rowLabels: [(UILabel, UILabel)] = []
    private var toggleLabels: [(UILabel, UILabel)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Completar biblioteca"
        titleLabel.font = Fonts.title(28)
        titleLabel.numberOfLines = 0
        stack.addArrangedSubview(titleLabel)
        intro.text = "Busca en Deezer e iTunes la carátula, el año y el género de cada álbum. Si el resultado coincide claramente se aplica solo; si hay duda queda en «Revisar» para que elijas tú."
        intro.font = Fonts.body(14); intro.numberOfLines = 0
        stack.addArrangedSubview(intro)

        let toggles = UIStackView()
        toggles.axis = .vertical
        let (r1, t1, s1, _) = toggleRow("Solo álbumes sin carátula", "Apágalo para revisar también los que ya tienen.", onlyMissing) { [weak self] in self?.onlyMissing = $0; self?.countPending() }
        let (r2, t2, s2, _) = toggleRow("Incluir música de iTunes", "Los cambios solo se ven en MusicVox.", includeSynced) { [weak self] in self?.includeSynced = $0; self?.countPending() }
        toggleLabels = [(t1, s1), (t2, s2)]
        toggles.addArrangedSubview(r1); toggles.addArrangedSubview(r2)
        stack.addArrangedSubview(glassCard(toggles))

        startButton.isOn = true
        startButton.addAction { [weak self] in
            guard let self = self else { return }
            if self.running { self.cancelled = true } else { self.start() }
        }
        stack.addArrangedSubview(startButton)
        progressBar.progressTintColor = Theme.accent
        stack.addArrangedSubview(progressBar)
        status.font = Fonts.body(13); status.numberOfLines = 0
        stack.addArrangedSubview(status)
        log.axis = .vertical; log.spacing = 6
        stack.addArrangedSubview(log)
        applyTheme()
        countPending()
    }

    private func pendingAlbums(completion: @escaping ([Album]) -> Void) {
        let albums = LibraryStore.shared.albums.filter { a in includeSynced ? true : a.hasFiles }
        let missing = onlyMissing
        DispatchQueue.global(qos: .userInitiated).async {
            let list = albums.filter { a in
                guard missing else { return true }
                guard let t = a.representative else { return false }
                return t.artwork(size: 60) == nil
            }
            DispatchQueue.main.async { completion(list) }
        }
    }

    private func countPending() {
        guard !running else { return }
        status.text = "Contando álbumes…"
        pendingAlbums { [weak self] list in
            guard let self = self, !self.running else { return }
            self.status.text = list.isEmpty ? "No hay álbumes pendientes con estas opciones." : "\(list.count) álbumes por revisar."
            self.progressBar.progress = 0
        }
    }

    private func start() {
        running = true; cancelled = false
        startButton.setTitle("Detener", for: .normal)
        log.arrangedSubviews.forEach { $0.removeFromSuperview() }
        rowLabels.removeAll()
        pendingAlbums { [weak self] list in self?.process(list, at: 0, applied: 0, review: 0) }
    }

    private func process(_ list: [Album], at i: Int, applied: Int, review: Int) {
        guard i < list.count, !cancelled else {
            running = false
            startButton.setTitle("Empezar", for: .normal)
            status.text = (cancelled ? "Detenido. " : "Terminado. ") + "\(applied) álbumes completados, \(review) para revisar."
            ArtworkCache.shared.clear()
            LibraryStore.shared.regroup()
            return
        }
        let a = list[i]
        progressBar.setProgress(Float(i) / Float(max(list.count, 1)), animated: true)
        status.text = "\(i + 1) de \(list.count): \(a.title)"
        MetaSearch.searchAlbums(album: a.title, artist: a.artist) { [weak self] results in
            guard let self = self else { return }
            let next: (Outcome) -> Void = { outcome in
                self.addLog(a, outcome)
                // Pausa corta para no saturar los servicios.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self.process(list, at: i + 1, applied: applied + (outcome == .applied ? 1 : 0), review: review + (outcome == .review ? 1 : 0))
                }
            }
            guard let best = results.first else { next(.none); return }
            let trackOK = best.trackCount == 0 || abs(best.trackCount - a.tracks.count) <= max(3, a.tracks.count / 2)
            if best.score >= 0.8 && trackOK && a.title != "Álbum desconocido" {
                MetaSearch.apply(best, to: a.tracks) { _ in next(.applied) }
            } else {
                next(.review)
            }
        }
    }

    private func addLog(_ a: Album, _ o: Outcome) {
        let t = UILabel(), d = UILabel()
        t.text = a.title; t.font = Fonts.body(14, .semibold)
        d.font = Fonts.body(12)
        switch o {
        case .applied: d.text = "✓ Completado · \(a.artist)"
        case .review: d.text = "Revisar · toca para elegir"
        case .none: d.text = "Sin resultados · \(a.artist)"
        }
        rowLabels.append((t, d))
        let s = UIStackView(arrangedSubviews: [t, d])
        s.axis = .vertical; s.spacing = 1
        s.isUserInteractionEnabled = false
        let c = UIControl()
        s.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: c.leadingAnchor), s.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            s.topAnchor.constraint(equalTo: c.topAnchor, constant: 4), s.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -4)
        ])
        if o != .applied {
            c.addAction { [weak self] in self?.navigationController?.pushViewController(AlbumMetadataViewController(tracks: a.tracks), animated: true) }
        }
        log.insertArrangedSubview(c, at: 0)
        applyTheme()
    }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        intro.textColor = theme.fg2
        status.textColor = theme.fg2
        progressBar.trackTintColor = theme.track
        for (a, b) in rowLabels + toggleLabels { a.textColor = theme.fg; b.textColor = theme.fg2 }
    }
}
