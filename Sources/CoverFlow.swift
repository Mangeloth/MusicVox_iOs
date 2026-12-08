import UIKit

/// Distribución tipo iPod clásico: la portada del centro de frente y las demás giradas en perspectiva.
final class CoverFlowLayout: UICollectionViewFlowLayout {
    override init() {
        super.init()
        scrollDirection = .horizontal
        minimumLineSpacing = 0
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func prepare() {
        super.prepare()
        guard let cv = collectionView, cv.bounds.width > 0, cv.bounds.height > 0 else { return }
        let side = min(cv.bounds.height * 0.62, cv.bounds.width * 0.42)
        itemSize = CGSize(width: side * 0.55, height: side)
        let inset = (cv.bounds.width - itemSize.width) / 2
        sectionInset = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool { true }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard let cv = collectionView, let attrs = super.layoutAttributesForElements(in: rect.insetBy(dx: -cv.bounds.width, dy: 0)) else { return nil }
        let center = cv.contentOffset.x + cv.bounds.width / 2
        let side = itemSize.height
        return attrs.compactMap { a in
            guard let c = a.copy() as? UICollectionViewLayoutAttributes else { return nil }
            let d = (c.center.x - center) / itemSize.width          // en "pasos" de portada
            let clamped = max(-1, min(1, d))
            var t = CATransform3DIdentity
            t.m34 = -1 / 900
            // Las laterales se apilan cerca del centro y giran 65°.
            t = CATransform3DTranslate(t, clamped * side * 0.28, 0, -abs(clamped) * side * 0.35)
            t = CATransform3DRotate(t, -clamped * .pi * 0.36, 0, 1, 0)
            c.size = CGSize(width: side, height: side)
            c.transform3D = t
            c.zIndex = 1000 - Int(abs(d) * 10)
            c.alpha = abs(d) > 6 ? 0 : 1
            return c
        }
    }

    override func targetContentOffset(forProposedContentOffset proposed: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
        guard let cv = collectionView else { return proposed }
        let step = itemSize.width
        let page = (proposed.x / step).rounded()
        let maxPage = CGFloat(max(cv.numberOfItems(inSection: 0) - 1, 0))
        return CGPoint(x: min(max(page, 0), maxPage) * step, y: proposed.y)
    }
}

final class CoverCell: UICollectionViewCell {
    let art = UIImageView()
    let reflection = UIImageView()
    private var token: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        art.contentMode = .scaleAspectFill
        art.clipsToBounds = true
        art.layer.cornerRadius = 4
        reflection.contentMode = .scaleAspectFill
        reflection.clipsToBounds = true
        reflection.transform = CGAffineTransform(scaleX: 1, y: -1)
        reflection.alpha = 0.25
        let mask = CAGradientLayer()
        mask.colors = [UIColor.clear.cgColor, UIColor.black.cgColor]
        mask.locations = [0.55, 1]
        reflection.layer.mask = mask
        contentView.addSubview(reflection)
        contentView.addSubview(art)
        layer.allowsEdgeAntialiasing = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func layoutSubviews() {
        super.layoutSubviews()
        art.frame = contentView.bounds
        reflection.frame = contentView.bounds.offsetBy(dx: 0, dy: contentView.bounds.height + 2)
        reflection.layer.mask?.frame = reflection.bounds
    }

    func configure(_ a: Album, side: CGFloat) {
        let ph = ArtworkCache.placeholder(a.title, size: side)
        art.image = ph; reflection.image = ph
        guard let t = a.representative else { return }
        token = t.id
        ArtworkCache.shared.image(for: t, size: side) { [weak self] img in
            guard let self = self, self.token == t.id, let img = img else { return }
            self.art.image = img; self.reflection.image = img
        }
    }
}

/// Carrusel de portadas a pantalla completa (horizontal). Tocar la del centro reproduce el álbum.
final class CoverFlowViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private let background = STGBackgroundView()
    private let layout = CoverFlowLayout()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let titleLabel = UILabel()
    private let artistLabel = UILabel()
    private let closeButton = iconButton(Icons.chevronDown, size: 44)
    private var albums: [Album] = []
    private var centered = -1
    var showsClose = false

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        albums = LibraryStore.shared.albums.sorted {
            ($0.artist.lowercased(), $0.title.lowercased()) < ($1.artist.lowercased(), $1.title.lowercased())
        }
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.showsHorizontalScrollIndicator = false
        collection.decelerationRate = .fast
        collection.register(CoverCell.self, forCellWithReuseIdentifier: "c")
        collection.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collection)
        titleLabel.font = Fonts.body(20, .bold)
        titleLabel.textAlignment = .center
        artistLabel.font = Fonts.body(15)
        artistLabel.textAlignment = .center
        let info = UIStackView(arrangedSubviews: [titleLabel, artistLabel])
        info.axis = .vertical; info.spacing = 2
        info.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(info)
        closeButton.isHidden = !showsClose
        closeButton.addAction { [weak self] in self?.dismiss(animated: true) }
        view.addSubview(closeButton)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor), background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.topAnchor.constraint(equalTo: view.topAnchor), background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            collection.leadingAnchor.constraint(equalTo: view.leadingAnchor), collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collection.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
            collection.bottomAnchor.constraint(equalTo: info.topAnchor, constant: -4),
            info.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            info.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            info.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -10),
            closeButton.topAnchor.constraint(equalTo: g.topAnchor, constant: 4),
            closeButton.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 8)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged), name: Settings.changed, object: nil)
        themeChanged()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Empieza en el álbum que está sonando, si lo hay.
        if let cur = PlayerEngine.shared.current, let i = albums.firstIndex(where: { $0.tracks.contains { $0.id == cur.id } }) {
            collection.setContentOffset(CGPoint(x: CGFloat(i) * layout.itemSize.width, y: 0), animated: false)
        }
        updateCentered()
    }

    @objc private func themeChanged() {
        let theme = Theme.current
        titleLabel.textColor = theme.fg
        artistLabel.textColor = theme.fg2
        closeButton.tintColor = theme.fg
    }

    private func updateCentered() {
        guard layout.itemSize.width > 0, !albums.isEmpty else { titleLabel.text = albums.isEmpty ? "Sin álbumes" : nil; return }
        let i = Int((collection.contentOffset.x / layout.itemSize.width).rounded())
        let idx = min(max(i, 0), albums.count - 1)
        guard idx != centered else { return }
        centered = idx
        titleLabel.text = albums[idx].title
        artistLabel.text = albums[idx].artist
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { updateCentered() }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { albums.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let c = collectionView.dequeueReusableCell(withReuseIdentifier: "c", for: indexPath) as! CoverCell
        c.configure(albums[indexPath.item], side: max(layout.itemSize.height, 120))
        return c
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if indexPath.item == centered {
            PlayerEngine.shared.play(albums[indexPath.item].tracks)
            if let cell = collectionView.cellForItem(at: indexPath) {
                UIView.animate(withDuration: 0.12, animations: { cell.alpha = 0.6 }) { _ in UIView.animate(withDuration: 0.2) { cell.alpha = 1 } }
            }
        } else {
            collection.setContentOffset(CGPoint(x: CGFloat(indexPath.item) * layout.itemSize.width, y: 0), animated: true)
        }
    }
}
