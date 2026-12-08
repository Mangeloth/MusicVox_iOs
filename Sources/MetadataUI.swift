import UIKit

/// Datos y carátula de un álbum, en tres pasos: 1 buscar en internet (con términos de búsqueda editables),
/// 2 editar a mano (álbum y cada canción), 3 carátula. Todo se guarda solo en MusicVox.
final class AlbumMetadataViewController: BaseViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UITextFieldDelegate, UIDocumentPickerDelegate {
    private let tracks: [Track]
    private let titleLabel = UILabel()
    private let art = ArtworkView(radius: 12)
    private let coverPreview = ArtworkView(radius: 9)
    private let current = UILabel()
    private let note = UILabel()
    private let noteMark = UILabel()
    // 1 · búsqueda (no cambia los datos)
    private let searchAlbum = UITextField()
    private let searchArtist = UITextField()
    private let searchHint = UILabel()
    private let searchButton = PillButton(title: "Buscar en todas las fuentes", height: 40)
    private let resultsStack = UIStackView()
    private let status = UILabel()
    // 2 · edición a mano
    private let albumField = UITextField()
    private let artistField = UITextField()
    private let yearField = UITextField()
    private let genreField = UITextField()
    private var numberFields: [UITextField] = []
    private var songFields: [UITextField] = []
    private let songsLabel = UILabel()
    // 3 · carátula
    private let removeCoverButton = PillButton(title: "Quitar la mía", height: 36)
    private let coverHint = UILabel()
    private let restoreButton = UIButton(type: .system)

    private var sectionLabels: [UILabel] = []
    private var resultLabels: [(UILabel, UILabel)] = []
    private var fieldLabels: [UILabel] = []
    private var fields: [UITextField] = []

    init(tracks: [Track]) {
        self.tracks = tracks.sorted { ($0.trackNumber == 0 ? Int.max : $0.trackNumber) < ($1.trackNumber == 0 ? Int.max : $1.trackNumber) }
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Datos del álbum"
        titleLabel.font = Fonts.title(28)
        stack.addArrangedSubview(titleLabel)

        art.widthAnchor.constraint(equalToConstant: 84).isActive = true
        art.heightAnchor.constraint(equalToConstant: 84).isActive = true
        current.numberOfLines = 0
        current.font = Fonts.body(14)
        let head = UIStackView(arrangedSubviews: [art, current])
        head.spacing = 14; head.alignment = .center
        stack.addArrangedSubview(head)

        // Aviso: dónde se guarda.
        noteMark.text = "✓"; noteMark.font = Fonts.body(18, .bold)
        noteMark.setContentHuggingPriority(.required, for: .horizontal)
        note.numberOfLines = 0
        note.font = Fonts.body(12)
        note.text = tracks.contains { $0.isSynced }
            ? "Todo se guarda al momento y solo en MusicVox. Apple Music, iTunes y tus otros equipos no cambian. Puedes restaurar cuando quieras."
            : "Todo se guarda al momento y solo en MusicVox, no dentro de tus archivos. Puedes restaurar cuando quieras."
        let noteRow = UIStackView(arrangedSubviews: [noteMark, note]); noteRow.spacing = 10; noteRow.alignment = .center
        stack.addArrangedSubview(glassCard(noteRow, padding: UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)))

        let rep = tracks.first
        let albumArtist = rep?.albumArtist.nonEmpty ?? rep?.artist ?? ""

        // 1 · Buscar en internet
        stack.addArrangedSubview(section("1 · Buscar en internet"))
        searchHint.text = "¿No aparece? Corrige aquí cómo buscarlo: solo cambia la búsqueda, no tus datos."
        searchHint.font = Fonts.body(11); searchHint.numberOfLines = 0
        searchButton.isOn = true
        searchButton.addAction { [weak self] in self?.search() }
        let s1 = UIStackView(arrangedSubviews: [labeled("Álbum", setup(searchAlbum, rep?.album ?? "", .default, .search)),
                                                labeled("Artista", setup(searchArtist, albumArtist, .default, .search)),
                                                searchHint, searchButton])
        s1.axis = .vertical; s1.spacing = 8
        stack.addArrangedSubview(glassCard(s1, padding: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)))
        status.font = Fonts.body(13); status.numberOfLines = 0; status.isHidden = true
        stack.addArrangedSubview(status)
        resultsStack.axis = .vertical; resultsStack.spacing = 8
        stack.addArrangedSubview(resultsStack)

        // 2 · Editar a mano
        stack.addArrangedSubview(section("2 · Editar a mano"))
        let yearGenre = UIStackView(arrangedSubviews: [labeled("Año", setup(yearField, "", .numberPad), width: 40),
                                                       labeled("Género", setup(genreField, rep?.genre ?? "", .default), width: 54)])
        yearGenre.spacing = 10
        yearField.widthAnchor.constraint(equalToConstant: 64).isActive = true
        songsLabel.text = tracks.count == 1 ? "Canción" : "Canciones"
        songsLabel.font = Fonts.body(12, .semibold)
        let s2 = UIStackView(arrangedSubviews: [labeled("Álbum", setup(albumField, rep?.album ?? "", .default)),
                                                labeled("Artista", setup(artistField, albumArtist, .default)),
                                                yearGenre, songsLabel])
        s2.axis = .vertical; s2.spacing = 8
        s2.setCustomSpacing(14, after: yearGenre)
        for (i, t) in tracks.enumerated() {
            let n = setup(UITextField(), t.trackNumber > 0 ? "\(t.trackNumber)" : "", .numberPad)
            n.textAlignment = .center
            n.placeholder = "\(i + 1)"
            n.widthAnchor.constraint(equalToConstant: 44).isActive = true
            let title = setup(UITextField(), t.title, .default)
            numberFields.append(n); songFields.append(title)
            let row = UIStackView(arrangedSubviews: [n, title]); row.spacing = 8
            s2.addArrangedSubview(row)
        }
        let save = PillButton(title: "Guardar cambios", height: 40)
        save.isOn = true
        save.addAction { [weak self] in self?.saveManual() }
        s2.setCustomSpacing(14, after: s2.arrangedSubviews.last!)
        s2.addArrangedSubview(save)
        stack.addArrangedSubview(glassCard(s2, padding: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)))

        // 3 · Carátula
        stack.addArrangedSubview(section("3 · Carátula"))
        coverPreview.widthAnchor.constraint(equalToConstant: 76).isActive = true
        coverPreview.heightAnchor.constraint(equalToConstant: 76).isActive = true
        let photos = PillButton(title: "Fotos", height: 36)
        photos.addAction { [weak self] in self?.pickPhoto(.photoLibrary) }
        let camera = PillButton(title: "Cámara", height: 36)
        camera.addAction { [weak self] in self?.pickPhoto(.camera) }
        camera.isEnabled = UIImagePickerController.isSourceTypeAvailable(.camera)
        camera.alpha = camera.isEnabled ? 1 : 0.4
        let files = PillButton(title: "Archivos", height: 36)
        files.addAction { [weak self] in self?.pickFile() }
        let paste = PillButton(title: "Pegar", height: 36)
        paste.addAction { [weak self] in self?.pasteCover() }
        let embedded = PillButton(title: "De una canción", height: 36)
        embedded.addAction { [weak self] in self?.pickEmbedded() }
        let google = PillButton(title: "Buscar imagen en Google", height: 36)
        google.addAction { [weak self] in self?.openGoogle() }
        removeCoverButton.addAction { [weak self] in
            guard let self = self else { return }
            MetadataStore.shared.removeCover(for: self.tracks)
            LibraryStore.shared.regroup()
            self.refreshHeader()
            self.toast("Volvió la carátula original")
        }
        let grid = pillGrid([photos, camera, files, paste, embedded, removeCoverButton], columns: 2)
        let top = UIStackView(arrangedSubviews: [coverPreview, grid]); top.spacing = 12; top.alignment = .center
        coverHint.text = "Si no está en ninguna fuente: búscala en Google, mantén presionada la imagen › Copiar, regresa y toca «Pegar». También sirve copiar el enlace de una imagen."
        coverHint.font = Fonts.body(11); coverHint.numberOfLines = 0
        let s3 = UIStackView(arrangedSubviews: [top, google, coverHint]); s3.axis = .vertical; s3.spacing = 10
        stack.addArrangedSubview(glassCard(s3, padding: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)))

        restoreButton.setTitle("Restaurar originales", for: .normal)
        restoreButton.titleLabel?.font = Fonts.body(14, .semibold)
        restoreButton.addAction { [weak self] in self?.confirmRestore() }
        stack.setCustomSpacing(18, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(restoreButton)

        refreshHeader()
        fillManual()
        applyTheme()
    }

    // MARK: Ayudantes de interfaz

    private func setup(_ f: UITextField, _ value: String, _ keyboard: UIKeyboardType, _ ret: UIReturnKeyType = .done) -> UITextField {
        f.text = value
        f.font = Fonts.body(15)
        f.keyboardType = keyboard
        f.returnKeyType = ret
        f.clearButtonMode = keyboard == .numberPad ? .never : .whileEditing
        f.autocorrectionType = .no
        f.delegate = self
        f.layer.cornerRadius = 9
        f.layer.borderWidth = 1 / UIScreen.main.scale
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10)); f.leftViewMode = .always
        f.translatesAutoresizingMaskIntoConstraints = false
        f.heightAnchor.constraint(equalToConstant: 36).isActive = true
        fields.append(f)
        return f
    }

    private func labeled(_ text: String, _ field: UITextField, width: CGFloat = 56) -> UIView {
        let l = UILabel()
        l.text = text; l.font = Fonts.body(12, .semibold)
        l.widthAnchor.constraint(equalToConstant: width).isActive = true
        fieldLabels.append(l)
        let row = UIStackView(arrangedSubviews: [l, field]); row.spacing = 8; row.alignment = .center
        return row
    }

    private func section(_ text: String) -> UILabel {
        let l = makeSection(text)
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(24, after: last) }
        sectionLabels.append(l)
        return l
    }

    private func refreshHeader() {
        let rep = tracks.first
        art.load(rep, size: 84, fallback: rep?.album ?? "♪")
        coverPreview.load(rep, size: 76, fallback: rep?.album ?? "♪")
        var lines = ["\(rep?.album ?? "")", rep?.albumArtist.nonEmpty ?? rep?.artist ?? ""]
        var extra: [String] = []
        if let y = rep?.year, y > 0 { extra.append("\(y)") }
        if let g = rep?.genre, !g.isEmpty { extra.append(g) }
        extra.append("\(tracks.count) \(tracks.count == 1 ? "canción" : "canciones")")
        lines.append(extra.joined(separator: " · "))
        current.text = lines.joined(separator: "\n")
        let mine = MetadataStore.shared.hasCover(tracks)
        removeCoverButton.isEnabled = mine
        removeCoverButton.alpha = mine ? 1 : 0.4
    }

    /// Pone en «Editar a mano» los datos actuales.
    private func fillManual() {
        let rep = tracks.first
        albumField.text = rep?.album
        artistField.text = rep?.albumArtist.nonEmpty ?? rep?.artist
        yearField.text = (rep?.year ?? 0) > 0 ? "\(rep!.year)" : ""
        genreField.text = rep?.genre
        for (i, t) in tracks.enumerated() {
            numberFields[i].text = t.trackNumber > 0 ? "\(t.trackNumber)" : ""
            songFields[i].text = t.title
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField === searchAlbum || textField === searchArtist { search() }
        return true
    }

    // MARK: Acciones

    private func saveManual() {
        view.endEditing(true)
        let album = albumField.text?.nonEmpty, artist = artistField.text?.nonEmpty
        let year = Int(yearField.text ?? ""), genre = genreField.text?.nonEmpty
        var perSong: [String: (String?, Int?)] = [:]
        for (i, t) in tracks.enumerated() {
            let title = songFields[i].text?.nonEmpty
            let num = Int(numberFields[i].text ?? "")
            perSong[t.id] = (title != t.title ? title : nil, num != nil && num != t.trackNumber ? num : nil)
        }
        MetadataStore.shared.update(tracks) { o, t in
            if let v = album, v != t.album { o.album = v }
            if let v = artist, v != t.albumArtist { o.albumArtist = v }
            if let v = year, v != t.year { o.year = v }
            if let v = genre, v != t.genre { o.genre = v }
            if let ps = perSong[t.id] {
                if let v = ps.0 { o.title = v }
                if let v = ps.1 { o.trackNumber = v }
            }
        }
        LibraryStore.shared.regroup()
        refreshHeader()
        toast("Guardado en MusicVox")
    }

    private func search() {
        view.endEditing(true)
        status.isHidden = false
        status.text = "Buscando en Deezer, iTunes (varios países), MusicBrainz\(MetaSearch.discogsToken.isEmpty ? "" : ", Discogs")\(MetaSearch.lastfmKey.isEmpty ? "" : ", Last.fm")…"
        resultsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resultLabels.removeAll()
        MetaSearch.searchAlbums(album: searchAlbum.text ?? "", artist: searchArtist.text ?? "") { [weak self] results in
            guard let self = self else { return }
            self.status.text = results.isEmpty
                ? "Sin resultados. Prueba escribir el álbum o el artista de otra forma (sin «Deluxe», sin acentos, solo una palabra clave…)."
                : "Elige el que corresponda:"
            for c in results.prefix(24) { self.resultsStack.addArrangedSubview(self.resultRow(c)) }
            self.applyTheme()
        }
    }

    private func resultRow(_ c: AlbumCandidate) -> UIView {
        let thumb = UIImageView()
        thumb.layer.cornerRadius = 8; thumb.clipsToBounds = true
        thumb.contentMode = .scaleAspectFill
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
        info.append(c.sourceLabel)
        d.text = info.joined(separator: " · "); d.font = Fonts.body(12); d.numberOfLines = 2
        resultLabels.append((t, d))
        let all = PillButton(title: "Usar todo", height: 30)
        all.titleLabel?.font = Fonts.body(12, .semibold)
        all.isOn = true
        all.addAction { [weak self] in self?.useAll(c) }
        let coverOnly = PillButton(title: "Solo carátula", height: 30)
        coverOnly.titleLabel?.font = Fonts.body(12, .semibold)
        coverOnly.addAction { [weak self] in self?.useCover(c) }
        let buttons = UIStackView(arrangedSubviews: [all, coverOnly, UIView()]); buttons.spacing = 8
        let texts = UIStackView(arrangedSubviews: [t, d, buttons])
        texts.axis = .vertical; texts.spacing = 2
        texts.setCustomSpacing(8, after: d)
        let row = UIStackView(arrangedSubviews: [thumb, texts])
        row.spacing = 12; row.alignment = .center
        return glassCard(row, padding: UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10))
    }

    private func useAll(_ c: AlbumCandidate) {
        status.text = "Aplicando \(c.title)…"
        MetaSearch.apply(c, to: tracks) { [weak self] _ in
            guard let self = self else { return }
            self.status.text = "Listo: se usaron los datos y la carátula de \(c.sourceLabel)."
            self.fillManual()
            self.refreshHeader()
            self.toast("Álbum actualizado")
        }
    }

    private func useCover(_ c: AlbumCandidate) {
        status.text = "Descargando carátula…"
        MetaSearch.applyCover(c, to: tracks) { [weak self] ok in
            guard let self = self else { return }
            self.status.text = ok ? "Listo: solo se cambió la carátula." : "No se pudo descargar la carátula."
            self.refreshHeader()
            if ok { self.toast("Carátula guardada") }
        }
    }

    private func pickPhoto(_ source: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(source) else { return }
        let p = UIImagePickerController()
        p.sourceType = source
        p.allowsEditing = true          // recorte cuadrado
        p.delegate = self
        present(p, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let img = (info[.editedImage] ?? info[.originalImage]) as? UIImage else { return }
        saveCover(img)
    }

    private func saveCover(_ img: UIImage, message: String = "Carátula guardada") {
        MetadataStore.shared.setCover(img, for: tracks)
        LibraryStore.shared.regroup()
        refreshHeader()
        toast(message)
    }

    private func pickFile() {
        let p = UIDocumentPickerViewController(documentTypes: ["public.image"], in: .import)
        p.delegate = self
        present(p, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let u = urls.first else { return }
        let access = u.startAccessingSecurityScopedResource()
        defer { if access { u.stopAccessingSecurityScopedResource() } }
        if let d = try? Data(contentsOf: u), let img = UIImage(data: d) { saveCover(img) } else { toast("Ese archivo no es una imagen") }
    }

    /// Pega una imagen copiada, o descarga la de un enlace copiado.
    private func pasteCover() {
        let pb = UIPasteboard.general
        if let img = pb.image { saveCover(img, message: "Carátula pegada"); return }
        let text = pb.url?.absoluteString ?? pb.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let u = URL(string: text), u.scheme?.hasPrefix("http") == true else {
            toast("No hay imagen ni enlace copiado"); return
        }
        status.isHidden = false
        status.text = "Descargando la imagen del enlace…"
        MetaSearch.image(u) { [weak self] img in
            guard let self = self else { return }
            if let img = img { self.status.text = "Listo: carátula desde el enlace."; self.saveCover(img, message: "Carátula pegada") }
            else { self.status.text = "Ese enlace no es una imagen. En Google, abre la imagen y elige «Copiar» o «Copiar enlace de la imagen»." }
        }
    }

    /// Usa la carátula que ya viene dentro de alguna de las canciones del álbum.
    private func pickEmbedded() {
        var found: [(Track, UIImage)] = []
        for t in tracks { if let img = t.originalArtwork(size: 600) { found.append((t, img)) } }
        guard !found.isEmpty else { toast("Ninguna canción trae carátula propia"); return }
        if found.count == 1 { saveCover(found[0].1); return }
        let a = UIAlertController(title: "Carátula de una canción", message: "Estas canciones traen su propia imagen:", preferredStyle: .actionSheet)
        for (t, img) in found.prefix(12) { a.addAction(UIAlertAction(title: t.title, style: .default) { [weak self] _ in self?.saveCover(img) }) }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.popoverPresentationController?.sourceView = coverPreview
        a.popoverPresentationController?.sourceRect = coverPreview.bounds
        present(a, animated: true)
    }

    private func openGoogle() {
        let q = "\(searchArtist.text ?? "") \(searchAlbum.text ?? "") album cover"
        var c = URLComponents(string: "https://www.google.com/search")
        c?.queryItems = [URLQueryItem(name: "tbm", value: "isch"), URLQueryItem(name: "q", value: q)]
        if let u = c?.url { UIApplication.shared.open(u) }
    }

    private func confirmRestore() {
        let a = UIAlertController(title: "Restaurar originales", message: "Se quitan la carátula y todos los datos que cambiaste en MusicVox para este álbum.", preferredStyle: .alert)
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
        note.textColor = theme.fg2
        noteMark.textColor = UIColor(hex: 0x34C759)
        status.textColor = theme.fg2
        searchHint.textColor = theme.fg3
        coverHint.textColor = theme.fg3
        songsLabel.textColor = theme.fg2
        sectionLabels.forEach { $0.textColor = theme.fg2 }
        fieldLabels.forEach { $0.textColor = theme.fg2 }
        for f in fields {
            f.textColor = theme.fg
            f.backgroundColor = theme.glass2
            f.layer.borderColor = theme.line.cgColor
            f.keyboardAppearance = theme.dark ? .dark : .light
        }
        restoreButton.tintColor = theme.accentText
        for (a, b) in resultLabels { a.textColor = theme.fg; b.textColor = theme.fg2 }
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
                // Si la fuente elegida no trae carátula, prueba con las de los otros resultados buenos.
                let alts = results.dropFirst().filter { $0.score >= 0.7 }.sorted { $0.coverTrust > $1.coverTrust }
                MetaSearch.apply(best, to: a.tracks, coverFallbacks: Array(alts.prefix(6))) { _ in next(.applied) }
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

/// Ajustes › Fuentes de carátulas: qué servicios se consultan y las claves opcionales de Discogs y Last.fm.
final class CoverSourcesViewController: BaseViewController, UITextFieldDelegate {
    private let titleLabel = UILabel()
    private var texts: [(UILabel, UILabel)] = []
    private var sections: [UILabel] = []
    private let discogsField = UITextField()
    private let lastfmField = UITextField()
    private var links: [UIButton] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = "Fuentes de carátulas"
        titleLabel.font = Fonts.title(28); titleLabel.numberOfLines = 2
        stack.addArrangedSubview(titleLabel)

        sections.append(makeSection("Siempre activas"))
        stack.addArrangedSubview(sections.last!)
        let on = UIStackView(); on.axis = .vertical; on.spacing = 12
        for (t, d) in [("Deezer", "Catálogo grande, carátulas en alta calidad."),
                       ("iTunes · 8 países", "México, EE. UU., España, Reino Unido, Japón, Brasil, Argentina y Alemania. Muchos discos solo están en una tienda."),
                       ("MusicBrainz", "Enciclopedia libre: discos raros, independientes y ediciones viejas (carátulas de Cover Art Archive).")] {
            on.addArrangedSubview(textBlock(t, d))
        }
        stack.addArrangedSubview(glassCard(on, padding: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)))

        sections.append(makeSection("Con clave gratis (opcional)"))
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sections.last!)
        stack.addArrangedSubview(keyCard("Discogs", "La base más grande de vinilos y ediciones locales. Entra a tu cuenta de Discogs › Configuración › Desarrolladores › «Generar token» y pégalo aquí.",
                                         field: discogsField, value: MetaSearch.discogsToken, placeholder: "Token personal",
                                         link: "https://www.discogs.com/settings/developers"))
        stack.addArrangedSubview(keyCard("Last.fm", "Ayuda con algunos discos que faltan en otros lados. Crea una «API account» en Last.fm (nombre y descripción cualquiera) y pega la «API key».",
                                         field: lastfmField, value: MetaSearch.lastfmKey, placeholder: "API key",
                                         link: "https://www.last.fm/api/account/create"))

        sections.append(makeSection("Si no aparece en ninguna"))
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sections.last!)
        stack.addArrangedSubview(glassCard(textBlock("Desde la pantalla del álbum", "En «3 · Carátula» puedes usar Fotos, Cámara, Archivos, pegar una imagen o enlace copiado, la carátula que traiga una canción, o buscarla en Google."),
                                           padding: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)))
        applyTheme()
    }

    private func textBlock(_ t: String, _ d: String) -> UIView {
        let a = UILabel(), b = UILabel()
        a.text = t; a.font = Fonts.body(15, .semibold)
        b.text = d; b.font = Fonts.body(12); b.numberOfLines = 0
        texts.append((a, b))
        let s = UIStackView(arrangedSubviews: [a, b]); s.axis = .vertical; s.spacing = 2
        return s
    }

    private func keyCard(_ t: String, _ d: String, field: UITextField, value: String, placeholder: String, link: String) -> UIView {
        field.text = value
        field.placeholder = placeholder
        field.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        field.autocapitalizationType = .none; field.autocorrectionType = .no
        field.clearButtonMode = .whileEditing; field.returnKeyType = .done
        field.delegate = self
        field.layer.cornerRadius = 9; field.layer.borderWidth = 1 / UIScreen.main.scale
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10)); field.leftViewMode = .always
        field.heightAnchor.constraint(equalToConstant: 38).isActive = true
        field.addTarget(self, action: #selector(saveKeys), for: .editingChanged)
        let open = UIButton(type: .system)
        open.setTitle("Abrir página para sacar la clave ›", for: .normal)
        open.titleLabel?.font = Fonts.body(13, .semibold)
        open.contentHorizontalAlignment = .left
        open.addAction { if let u = URL(string: link) { UIApplication.shared.open(u) } }
        links.append(open)
        let s = UIStackView(arrangedSubviews: [textBlock(t, d), field, open]); s.axis = .vertical; s.spacing = 8
        return glassCard(s, padding: UIEdgeInsets(top: 12, left: 14, bottom: 8, right: 14))
    }

    @objc private func saveKeys() {
        MetaSearch.discogsToken = discogsField.text ?? ""
        MetaSearch.lastfmKey = lastfmField.text ?? ""
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); saveKeys(); return true }

    override func applyTheme() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        sections.forEach { $0.textColor = theme.fg2 }
        for (a, b) in texts { a.textColor = theme.fg; b.textColor = theme.fg2 }
        for f in [discogsField, lastfmField] {
            f.textColor = theme.fg; f.backgroundColor = theme.glass2; f.layer.borderColor = theme.line.cgColor
            f.keyboardAppearance = theme.dark ? .dark : .light
        }
        links.forEach { $0.tintColor = theme.accentText }
    }
}
