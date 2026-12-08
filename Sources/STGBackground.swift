import UIKit

/// Las 7 paletas de la tira LED STG (4 paradas de color cada una).
enum STGPalette: String, CaseIterable {
    case fire = "FIRE", ice = "ICE", uv = "UV", ocean = "OCEAN", toxic = "TOXIC", sunset = "SUNSET", stage = "STAGE"

    var stops: [[CGFloat]] {
        switch self {
        case .fire: return [[0, 0, 0], [120, 0, 0], [255, 80, 0], [255, 220, 70]]
        case .ice: return [[0, 0, 28], [0, 45, 220], [0, 210, 255], [220, 250, 255]]
        case .uv: return [[18, 0, 70], [40, 0, 220], [130, 0, 255], [255, 70, 220]]
        case .ocean: return [[0, 8, 35], [0, 45, 180], [0, 180, 230], [0, 245, 210]]
        case .toxic: return [[0, 18, 0], [0, 150, 35], [120, 255, 0], [255, 235, 0]]
        case .sunset: return [[100, 0, 0], [255, 65, 0], [255, 0, 155], [150, 0, 255]]
        case .stage: return [[55, 60, 70], [170, 180, 195], [190, 235, 255], [255, 255, 255]]
        }
    }

    /// Color de la paleta para un valor entre 0 y 1.
    func color(_ value: CGFloat, alpha: CGFloat = 1) -> UIColor { STGPalette.mix(stops, value, alpha: alpha) }

    static func mix(_ stops: [[CGFloat]], _ value: CGFloat, alpha: CGFloat = 1) -> UIColor {
        let x = min(max(value, 0), 1) * 3
        let i = min(2, Int(x)), f = x - CGFloat(i)
        let a = stops[i], b = stops[i + 1]
        func m(_ k: Int) -> CGFloat { (a[k] + (b[k] - a[k]) * f) / 255 }
        return UIColor(red: m(0), green: m(1), blue: m(2), alpha: alpha)
    }
}

/// Las 8 animaciones de fondo (v2): formas libres en lugar de franjas de tira LED.
enum STGAnimation: String, CaseIterable {
    case aurora = "AURORA", nebula = "NEBULA", ondas = "ONDAS", cortina = "CORTINA"
    case orbitas = "ORBITAS", lava = "LAVA", prisma = "PRISMA", nucleo = "NUCLEO"

    var title: String {
        switch self {
        case .aurora: return "Aurora"
        case .nebula: return "Nebulosa"
        case .ondas: return "Ondas"
        case .cortina: return "Cortina"
        case .orbitas: return "Órbitas"
        case .lava: return "Lava"
        case .prisma: return "Prisma"
        case .nucleo: return "Núcleo"
        }
    }
}

/// Una forma del fondo en un cuadro de la animación.
private struct Sprite {
    enum Kind { case glow, dot, band, ring, plane, ray }
    var kind: Kind
    var center: CGPoint
    var size: CGSize
    var tone: CGFloat          // posición en la paleta (0…1)
    var tone2: CGFloat = 0
    var alpha: CGFloat = 1     // opacidad del color
    var opacity: CGFloat = 1   // opacidad de la capa
    var angle: CGFloat = 0     // radianes
    var skew: CGFloat = 0
    var offset: CGFloat = 0    // para rayos: distancia desde el centro
    var border: CGFloat = 0
}

/// Fondo animado a pantalla completa. Dibuja con capas nativas (degradados radiales y lineales), sin Metal,
/// para que también corra en iPhone 6 y iPad mini 2.
final class STGBackgroundView: UIView {
    private var pool: [CAGradientLayer] = []
    private let veil = CAGradientLayer()
    private let canvas = CALayer()
    private let cover = CALayer()           // portada desenfocada (modo Portada)
    private var coverTrackId: String?
    private var link: CADisplayLink?
    private let startTime = CACurrentMediaTime()

    /// Energía de la música (0…1). Si no hay, se simula un golpe a 120 BPM.
    var musicEnergy: (() -> Double)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        cover.contentsGravity = .resizeAspectFill
        cover.masksToBounds = true
        layer.addSublayer(cover)
        layer.addSublayer(canvas)
        layer.addSublayer(veil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: Settings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(trackChanged), name: PlayerEngine.changed, object: nil)
        settingsChanged()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    deinit { link?.invalidate(); NotificationCenter.default.removeObserver(self) }

    /// En iPad, las pantallas dentro de la columna central no pintan su propio fondo:
    /// lo pone una sola vez la pantalla principal detrás de las tres columnas.
    private var embedded: Bool {
        var v = superview
        while let s = v { if s is EmbeddedContentView { return true }; v = s.superview }
        return false
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { link?.invalidate(); link = nil } else { settingsChanged() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        canvas.frame = bounds
        veil.frame = bounds
        // Un poco más grande que la pantalla para que el movimiento no deje orillas.
        cover.bounds = bounds.insetBy(dx: -bounds.width * 0.12, dy: -bounds.height * 0.12)
        cover.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
        renderFrame()
    }

    @objc private func settingsChanged() {
        let s = Settings.shared, theme = Theme.current
        backgroundColor = theme.base
        let b = theme.base
        veil.colors = [b.withAlphaComponent(theme.dark ? 0.35 : 0.5).cgColor,
                       b.withAlphaComponent(theme.dark ? 0.10 : 0.2).cgColor,
                       b.withAlphaComponent(theme.dark ? 0.50 : 0.6).cgColor]
        let mode = s.backgroundMode
        if mode == .cover {
            veil.colors = [b.withAlphaComponent(theme.dark ? 0.55 : 0.6).cgColor,
                           b.withAlphaComponent(theme.dark ? 0.35 : 0.45).cgColor,
                           b.withAlphaComponent(theme.dark ? 0.75 : 0.75).cgColor]
        }
        veil.locations = [0, 0.45, 1]
        canvas.isHidden = mode != .animation
        cover.isHidden = mode != .cover
        if mode == .cover { trackChanged() }
        let hide = window != nil && embedded
        isHidden = hide
        let moving = mode == .animation || (mode == .cover && (s.reactive || !s.lite))
        let animate = moving && window != nil && !hide
        if animate && link == nil {
            let l = CADisplayLink(target: self, selector: #selector(tick))
            l.add(to: .main, forMode: .common)
            link = l
        } else if !animate {
            link?.invalidate(); link = nil
        }
        link?.preferredFramesPerSecond = s.lite ? 20 : 30
        renderFrame()
    }

    @objc private func tick() { renderFrame() }

    /// Carga la portada de la canción actual, la reduce y la desenfoca (barato también en iPhone 6).
    @objc private func trackChanged() {
        guard Settings.shared.backgroundMode == .cover else { return }
        let t = PlayerEngine.shared.current
        guard t?.id != coverTrackId || cover.contents == nil else { return }
        coverTrackId = t?.id
        guard let track = t else { setCover(nil); return }
        ArtworkCache.shared.image(for: track, size: 300) { [weak self] img in
            guard let self = self, self.coverTrackId == track.id else { return }
            DispatchQueue.global(qos: .userInitiated).async {
                let blurred = img.flatMap { STGBackgroundView.blur($0) }
                DispatchQueue.main.async { if self.coverTrackId == track.id { self.setCover(blurred) } }
            }
        }
    }

    private func setCover(_ img: CGImage?) {
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.8
        cover.add(fade, forKey: "fade")
        cover.contents = img
        // Sin portada, el fondo queda con el color del tema.
    }

    private static let blurContext = CIContext(options: [.workingColorSpace: NSNull()])

    static func blur(_ img: UIImage) -> CGImage? {
        let side: CGFloat = 96
        let r = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let small = r.image { _ in img.draw(in: CGRect(x: 0, y: 0, width: side, height: side)) }
        guard let ci = CIImage(image: small) else { return nil }
        let clamped = ci.clampedToExtent()
        guard let f = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputImageKey: clamped, kCIInputRadiusKey: 7]),
              let out = f.outputImage?.cropped(to: ci.extent) else { return nil }
        // Se aviva un poco el color para que no se vea lavado.
        let vivid = out.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.35])
        return blurContext.createCGImage(vivid, from: ci.extent)
    }

    /// Golpe simulado a 120 BPM (vista previa del modo reactivo).
    static func simulatedBeat(_ t: Double) -> Double {
        exp(-(t.truncatingRemainder(dividingBy: 500) / 500) * 5) * (0.7 + 0.3 * abs(sin(t / 2000)))
    }

    private func renderFrame() {
        guard bounds.width > 0 else { return }
        let s = Settings.shared, theme = Theme.current
        if s.backgroundMode == .cover { renderCover(); return }
        if s.backgroundMode == .none { return }
        let on = s.backgroundOn
        let t = on ? (CACurrentMediaTime() - startTime) * 1000 : 4200
        let react = s.reactive && on
        var e: CGFloat = 0
        if react {
            let p = PlayerEngine.shared
            if let v = musicEnergy?() ?? p.visualEnergy { e = CGFloat(v) }
            else if p.current != nil && !p.isPlaying { e = 0 }
            else { e = CGFloat(STGBackgroundView.simulatedBeat(t)) }
        }
        var sprites = STGBackgroundView.sprites(s.animation, t: t, e: e, react: react, lite: s.lite, size: bounds.size)
        // Agudos: los puntos crecen y aparecen destellos chicos que se apagan rápido (platillos).
        if react {
            var tr: CGFloat = 0
            let p = PlayerEngine.shared
            if let v = p.visualTreble { tr = CGFloat(v) }
            else if !(p.current != nil && !p.isPlaying) { tr = CGFloat(STGBackgroundView.simulatedBeat(t + 250)) * 0.8 }
            for k in sprites.indices where sprites[k].kind == .dot {
                sprites[k].size.width *= 1 + 0.7 * tr
                sprites[k].size.height *= 1 + 0.7 * tr
                sprites[k].opacity *= 0.55 + 0.7 * tr
            }
            let W = bounds.width, H = bounds.height
            let slot = floor(t / 180)          // los destellos cambian de lugar cada 180 ms
            func rnd(_ n: Double) -> CGFloat { let x = sin(n * 91.345 + 7.13) * 43758.5453; return CGFloat(x - floor(x)) }
            for k in 0..<(s.lite ? 4 : 9) {
                let seed = slot * 13 + Double(k) * 7.7
                let sz = (0.025 + 0.035 * rnd(seed + 3)) * min(W, H) * (0.6 + 0.8 * tr)
                sprites.append(Sprite(kind: .dot, center: CGPoint(x: rnd(seed) * W, y: rnd(seed + 1) * H),
                                      size: CGSize(width: sz, height: sz), tone: 0.85 + 0.15 * rnd(seed + 2), alpha: 1,
                                      opacity: pow(tr, 1.6) * (0.5 + 0.5 * rnd(seed + 5))))
            }
        }
        let stops = s.coverColors ? CoverTint.shared.stops(fallback: s.palette.stops) : s.palette.stops
        let strength = CGFloat(s.level) * (theme.dark ? 1 : 0.7)

        CATransaction.begin(); CATransaction.setDisableActions(true)
        while pool.count < sprites.count {
            let g = CAGradientLayer()
            canvas.addSublayer(g)
            pool.append(g)
        }
        for (i, g) in pool.enumerated() {
            guard i < sprites.count else { g.isHidden = true; continue }
            g.isHidden = false
            apply(sprites[i], to: g, stops: stops, strength: strength)
        }
        CATransaction.commit()
    }

    /// Portada: deriva lenta y, si está activado «Reactivo», late con los graves.
    private func renderCover() {
        let s = Settings.shared
        let t = (CACurrentMediaTime() - startTime)
        var e: CGFloat = 0
        if s.reactive, let v = PlayerEngine.shared.visualEnergy { e = CGFloat(v) }
        let drift = s.lite ? 0 : CGFloat(1)
        let dx = sin(t / 11) * bounds.width * 0.05 * drift
        let dy = cos(t / 13) * bounds.height * 0.04 * drift
        let scale = 1 + 0.05 * e
        let rot = sin(t / 17) * 0.03 * drift
        CATransaction.begin(); CATransaction.setDisableActions(true)
        cover.setAffineTransform(CGAffineTransform(translationX: dx, y: dy).rotated(by: rot).scaledBy(x: scale, y: scale))
        cover.opacity = Float(min(1, 0.75 + 0.25 * e))
        CATransaction.commit()
    }

    private func apply(_ sp: Sprite, to g: CAGradientLayer, stops: [[CGFloat]], strength: CGFloat) {
        let c = STGPalette.mix(stops, sp.tone, alpha: sp.alpha)
        let clear = STGPalette.mix(stops, sp.tone, alpha: 0)
        g.transform = CATransform3DIdentity
        g.anchorPoint = sp.kind == .ray ? CGPoint(x: 0.5, y: 1) : CGPoint(x: 0.5, y: 0.5)
        g.bounds = CGRect(origin: .zero, size: sp.size)
        g.position = sp.center
        g.opacity = Float(min(max(sp.opacity * strength, 0), 1))
        g.borderWidth = 0
        g.cornerRadius = 0
        g.locations = nil
        switch sp.kind {
        case .glow:
            g.type = .radial
            g.colors = [c.cgColor, clear.cgColor]
            g.startPoint = CGPoint(x: 0.5, y: 0.5); g.endPoint = CGPoint(x: 1, y: 1)
        case .dot:
            g.type = .radial
            g.colors = [c.cgColor, clear.cgColor]
            g.locations = [0, 0.7]
            g.startPoint = CGPoint(x: 0.5, y: 0.5); g.endPoint = CGPoint(x: 1, y: 1)
        case .band:
            g.type = .radial
            g.colors = [STGPalette.mix(stops, 0.95, alpha: 0.9).cgColor, c.cgColor, clear.cgColor]
            g.locations = [0, 0.45, 1]
            g.startPoint = CGPoint(x: 0.5, y: 0.55); g.endPoint = CGPoint(x: 1, y: 1)
        case .ring:
            g.type = .axial
            g.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor]
            g.borderWidth = sp.border
            g.borderColor = c.cgColor
            g.cornerRadius = sp.size.width / 2
        case .plane:
            g.type = .axial
            g.colors = [clear.cgColor, STGPalette.mix(stops, sp.tone2, alpha: sp.alpha).cgColor]
            g.startPoint = CGPoint(x: 0, y: 0); g.endPoint = CGPoint(x: 1, y: 1)
            g.cornerRadius = sp.size.width * 0.16
        case .ray:
            g.type = .axial
            g.colors = [STGPalette.mix(stops, 0.95).cgColor, STGPalette.mix(stops, 0.5, alpha: 0.2).cgColor]
            g.startPoint = CGPoint(x: 0.5, y: 0); g.endPoint = CGPoint(x: 0.5, y: 1)
            g.cornerRadius = sp.size.width / 2
        }
        var tr = CATransform3DMakeRotation(sp.angle, 0, 0, 1)
        if sp.skew != 0 {
            var k = CATransform3DIdentity
            k.m21 = tan(sp.skew)
            tr = CATransform3DConcat(k, tr)
        }
        if sp.kind == .ray { tr = CATransform3DTranslate(tr, 0, -sp.offset, 0) }
        g.transform = tr
    }

    // MARK: - Las 8 animaciones

    private static func sprites(_ anim: STGAnimation, t: Double, e: CGFloat, react: Bool, lite: Bool, size: CGSize) -> [Sprite] {
        let W = size.width / 100, H = size.height / 100
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * W, y: y * H) }
        func sq(_ s: CGFloat) -> CGSize { CGSize(width: s * W, height: s * W) }
        func S(_ x: Double) -> CGFloat { CGFloat(sin(x)) }
        func C(_ x: Double) -> CGFloat { CGFloat(cos(x)) }
        func fr(_ x: Double) -> Double { x - floor(x) }
        func rnd(_ n: Double) -> Double { fr(sin(n * 91.345 + 7.13) * 43758.5453) }
        var out: [Sprite] = []

        switch anim {
        case .aurora:
            for k in 0..<5 {
                let d = Double(k)
                let s = (95 + 25 * S(t / 3100 + d * 1.7)) * (1 + 0.3 * e)
                out.append(Sprite(kind: .glow, center: P(50 + 38 * S(t / (5200 + d * 900) + d * 1.3), 50 + 36 * S(t / (6100 + d * 700) + d * 2.1)),
                                  size: sq(s), tone: 0.35 + 0.16 * CGFloat(k), alpha: 0.95))
            }
        case .nebula:
            out.append(Sprite(kind: .glow, center: P(30, 35), size: sq(120), tone: 0.35, alpha: 0.6))
            out.append(Sprite(kind: .glow, center: P(75, 75), size: sq(110), tone: 0.55, alpha: 0.5))
            for j in 0..<(lite ? 22 : 40) {
                let d = Double(j)
                let sp = 0.000035 + 0.00007 * rnd(d + 3)
                let y = 112 - CGFloat(fr(rnd(d) + t * sp * Double(1 + 2.5 * e))) * 124
                let s = CGFloat(1 + 2.6 * rnd(d + 7)) * (1 + 0.8 * e)
                out.append(Sprite(kind: .dot, center: P(CGFloat(rnd(d + 11)) * 100 + 3 * S(t / 1700 + d), y), size: sq(s),
                                  tone: CGFloat(0.75 + 0.25 * rnd(d + 5)), opacity: 0.35 + 0.65 * abs(S(t / 650 + d * 1.9))))
            }
        case .ondas:
            out.append(Sprite(kind: .glow, center: P(50, 60), size: sq(70 + 30 * e), tone: 0.45, alpha: 0.8))
            let period: Double = react ? 500 : 1400
            for k in 0..<6 {
                let age = CGFloat(fr(t / (period * 6) + Double(k) / 6))
                out.append(Sprite(kind: .ring, center: P(50, 60), size: sq(8 + age * 200), tone: 0.55 + 0.45 * (1 - age),
                                  opacity: pow(1 - age, 1.4), border: 1.5 + 3 * (1 - age)))
            }
        case .cortina:
            for k in 0..<5 {
                let d = Double(k)
                out.append(Sprite(kind: .band, center: P(10 + 20 * CGFloat(k) + 12 * S(t / 2300 + d * 1.4), 48 + 6 * S(t / 2900 + d)),
                                  size: CGSize(width: 30 * W * (1 + 0.6 * e), height: 135 * H), tone: 0.45 + 0.12 * CGFloat(k), alpha: 0.8,
                                  opacity: 0.55 + 0.35 * S(t / 1300 + d * 2), angle: 0.21 * S(t / 3100 + d), skew: 0.28 * S(t / 1900 + d * 0.7)))
            }
        case .orbitas:
            out.append(Sprite(kind: .glow, center: P(50, 50), size: sq(60 + 25 * e), tone: 0.5, alpha: 0.85))
            for k in 0..<6 {
                let d = Double(k), dir: Double = k % 2 == 1 ? 1 : -1
                let rx = 16 + 7 * CGFloat(k), ry = rx * 1.25
                for g in 0..<(lite ? 3 : 5) {
                    let a = dir * t / (2000 + 450 * d) + d * 1.1 - dir * Double(g) * 0.11
                    let s = (5.5 - CGFloat(g) * 0.9) * (1 + 0.6 * e)
                    out.append(Sprite(kind: .dot, center: CGPoint(x: (50 + rx * C(a)) * W, y: 50 * H + ry * S(a) * W), size: sq(s),
                                      tone: 1, opacity: 1 - CGFloat(g) * 0.2))
                }
            }
        case .lava:
            out.append(Sprite(kind: .glow, center: P(50, 108), size: CGSize(width: 150 * W, height: 80 * W), tone: 0.6, alpha: 0.9))
            for k in 0..<7 {
                let d = Double(k)
                let s = CGFloat(32 + 16 * rnd(d)) * (1 + 0.25 * e)
                let y = 118 - CGFloat(fr(t / (16000 + d * 2300) + rnd(d + 9))) * 136
                out.append(Sprite(kind: .glow, center: P(12 + CGFloat(k) * 12.5 + 9 * S(t / 2700 + d), y),
                                  size: CGSize(width: s * W, height: s * W * (1 + 0.15 * S(t / 900 + d))), tone: 0.45 + 0.08 * CGFloat(k), alpha: 0.95))
            }
        case .prisma:
            for k in 0..<6 {
                let d = Double(k), dir: Double = k % 2 == 1 ? 1 : -1
                let sc = (0.45 + 0.13 * CGFloat(k)) * (1 + 0.15 * e)
                out.append(Sprite(kind: .plane, center: P(50, 50), size: sq(75 * sc), tone: 0.35 + 0.1 * CGFloat(k), tone2: 0.55 + 0.08 * CGFloat(k),
                                  alpha: 0.6, angle: CGFloat((dir * t / (60 + 18 * d) + d * 30) * .pi / 180)))
            }
        case .nucleo:
            out.append(Sprite(kind: .glow, center: P(50, 50), size: sq(130), tone: 0.35, alpha: 0.5))
            out.append(Sprite(kind: .glow, center: P(50, 50), size: sq(55 + 30 * e), tone: 0.7, alpha: 0.95))
            let rays = lite ? 20 : 32
            for k in 0..<rays {
                let d = Double(k)
                let sp = 0.5 + 0.5 * S(t / 170 + d * 0.9) * S(t / 530 + d * 0.4)
                let L = 8 + 24 * (react ? min(max(sp * (0.4 + e), 0), 1.2) : sp)
                out.append(Sprite(kind: .ray, center: P(50, 50), size: CGSize(width: 1.6 * W, height: L * W), tone: 0.9,
                                  angle: CGFloat((d * 360 / Double(rays) + t / 120) * .pi / 180), offset: 15 * W))
            }
        }
        return out
    }
}

/// Contenedor cuyas pantallas internas no dibujan fondo propio (iPad).
class EmbeddedContentView: UIView {}


/// Colores sacados de la carátula que suena, con un cambio suave entre canciones.
final class CoverTint {
    static let shared = CoverTint()
    private var from: [[CGFloat]]?
    private var to: [[CGFloat]]?
    private var changedAt: CFTimeInterval = 0
    private var trackId: String?

    private init() {
        NotificationCenter.default.addObserver(self, selector: #selector(update), name: PlayerEngine.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(update), name: Settings.changed, object: nil)
    }

    func stops(fallback: [[CGFloat]]) -> [[CGFloat]] {
        if trackId == nil { update() }
        guard let target = to else { return fallback }
        let k = CGFloat(min(max((CACurrentMediaTime() - changedAt) / 1.5, 0), 1))
        let a = from ?? fallback
        let ease = k * k * (3 - 2 * k)
        return (0..<4).map { i in (0..<3).map { c in a[i][c] + (target[i][c] - a[i][c]) * ease } }
    }

    @objc private func update() {
        guard Settings.shared.coverColors, let t = PlayerEngine.shared.current else { return }
        guard t.id != trackId else { return }
        trackId = t.id
        ArtworkCache.shared.image(for: t, size: 300) { [weak self] img in
            guard let self = self, self.trackId == t.id else { return }
            let new = img.flatMap { CoverTint.extract($0) }
            // Se parte del color que se ve ahora mismo, para que el cambio no salte.
            self.from = self.to == nil ? nil : self.stops(fallback: Settings.shared.palette.stops)
            self.to = new
            self.changedAt = CACurrentMediaTime()
        }
    }

    /// Dos colores dominantes (por tono, pesando lo saturado y brillante) convertidos en 4 escalones de paleta.
    static func extract(_ img: UIImage) -> [[CGFloat]]? {
        let side = 16
        var px = [UInt8](repeating: 0, count: side * side * 4)
        guard let cg = img.cgImage, let ctx = CGContext(data: &px, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        var buckets = [(w: CGFloat, r: CGFloat, g: CGFloat, b: CGFloat)](repeating: (0, 0, 0, 0), count: 12)
        var grayWeight: CGFloat = 0
        for i in 0..<(side * side) {
            let r = CGFloat(px[i * 4]) / 255, g = CGFloat(px[i * 4 + 1]) / 255, b = CGFloat(px[i * 4 + 2]) / 255
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            UIColor(red: r, green: g, blue: b, alpha: 1).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            let w = s * s * v
            if s < 0.18 { grayWeight += v; continue }
            let k = min(11, Int(h * 12))
            buckets[k].w += w; buckets[k].r += r * w; buckets[k].g += g * w; buckets[k].b += b * w
        }
        let ranked = buckets.enumerated().filter { $0.element.w > 0 }.sorted { $0.element.w > $1.element.w }
        func col(_ x: (w: CGFloat, r: CGFloat, g: CGFloat, b: CGFloat)) -> UIColor { UIColor(red: x.r / x.w, green: x.g / x.w, blue: x.b / x.w, alpha: 1) }
        guard let first = ranked.first, first.element.w > 0.4 else {
            // Portada casi sin color: luces blancas y grises, como la paleta STAGE.
            return grayWeight > 0 ? STGPalette.stage.stops : nil
        }
        // Segundo color: el siguiente con tono lo bastante distinto; si no hay, una variante del primero.
        let second = ranked.dropFirst().first { abs($0.offset - first.offset) >= 2 && abs($0.offset - first.offset) <= 10 }
        let c1 = col(first.element)
        let c2 = second.map { col($0.element) } ?? {
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c1.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            return UIColor(hue: (h + 0.08).truncatingRemainder(dividingBy: 1), saturation: s, brightness: min(1, v * 1.2), alpha: 1)
        }()
        func tuned(_ c: UIColor, sat: CGFloat, bri: CGFloat) -> [CGFloat] {
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            let o = UIColor(hue: h, saturation: min(1, s * sat), brightness: min(1, bri), alpha: 1)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
            o.getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r * 255, g * 255, b * 255]
        }
        return [tuned(c1, sat: 1.2, bri: 0.25), tuned(c1, sat: 1.25, bri: 0.85), tuned(c2, sat: 1.2, bri: 1), tuned(c2, sat: 0.55, bri: 1)]
    }
}
