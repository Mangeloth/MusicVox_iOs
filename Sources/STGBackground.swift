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
    func color(_ value: CGFloat) -> UIColor {
        let x = min(max(value, 0), 1) * 3
        let i = min(2, Int(x)), f = x - CGFloat(i)
        let a = stops[i], b = stops[i + 1]
        func mix(_ k: Int) -> CGFloat { (a[k] + (b[k] - a[k]) * f) / 255 }
        return UIColor(red: mix(0), green: mix(1), blue: mix(2), alpha: 1)
    }
}

/// Las 8 animaciones de la tira LED STG. Cada una da la intensidad (0…1) del segmento `i` (0…11) en el tiempo `t` (ms).
enum STGAnimation: String, CaseIterable {
    case fire = "FIRE", monitor = "MONITOR", pulse = "PULSE", prism = "PRISM", comet = "COMET", scanner = "SCANNER", wave = "WAVE", rain = "RAIN"

    func value(_ i: Int, _ t: Double) -> Double {
        let n = Double(i)
        func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
        func fract(_ x: Double) -> Double { x - floor(x) }
        switch self {
        case .fire:
            return clamp(0.45 + 0.5 * sin(t / 130 + n * 1.7) * sin(t / 77 + n * 2.3)) * (1 - abs(n - 5.5) / 9)
        case .monitor:
            let level = 0.55 + 0.35 * sin(t / 350) * sin(t / 110)
            if n / 11 < level { return 0.25 + 0.75 * n / 11 }
            return abs(n / 11 - level - 0.02) < 0.05 ? 1 : 0
        case .pulse:
            return clamp(1 - abs(abs(n - 5.5) - (t / 130).truncatingRemainder(dividingBy: 7)) / 1.6)
        case .prism:
            return ((Int(floor(n / 2 + t / 260)) % 2) != 0 ? 0.9 : 0.05) * (0.4 + 0.6 * n / 11)
        case .comet:
            return clamp(1 - abs(n - (11 - abs((t / 110).truncatingRemainder(dividingBy: 22) - 11))) / 4)
        case .scanner:
            return clamp(1 - abs(n - (11 - abs((t / 90).truncatingRemainder(dividingBy: 22) - 11))) / 1.8)
        case .wave:
            return 0.5 + 0.5 * sin(n * 0.6 + t / 250) * sin(t / 900 + n * 0.2)
        case .rain:
            let r = fract(sin(n * 91.3 + floor(t / 160) * 17.1) * 43758.5)
            return r > 0.78 ? 1 - fract(t / 160) * 0.8 : 0
        }
    }
}

/// Fondo animado a pantalla completa: 12 franjas de luz difuminada que siguen la animación y paleta elegidas.
final class STGBackgroundView: UIView {
    private let segments = 12
    private var columns: [CAGradientLayer] = []
    private let veil = CAGradientLayer()
    private var link: CADisplayLink?
    private var startTime = CACurrentMediaTime()

    /// Energía de la música (0…1). Mientras no hay reproductor se simula un golpe a 120 BPM.
    var musicEnergy: (() -> Double)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        for _ in 0..<segments {
            let g = CAGradientLayer()
            g.startPoint = CGPoint(x: 0, y: 0.5)
            g.endPoint = CGPoint(x: 1, y: 0.5)
            g.locations = [0, 0.5, 1]
            layer.addSublayer(g)
            columns.append(g)
        }
        layer.addSublayer(veil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: Settings.changed, object: nil)
        settingsChanged()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    deinit { link?.invalidate(); NotificationCenter.default.removeObserver(self) }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { link?.invalidate(); link = nil } else { settingsChanged() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let w = bounds.width / CGFloat(segments)
        for (i, g) in columns.enumerated() {
            // Cada franja es más ancha que su segmento para que se mezclen entre sí.
            g.frame = CGRect(x: CGFloat(i) * w - w * 1.1, y: -bounds.height * 0.05, width: w * 3.2, height: bounds.height * 1.1)
        }
        veil.frame = bounds
        CATransaction.commit()
        renderFrame()
    }

    @objc private func settingsChanged() {
        let s = Settings.shared, theme = Theme.current
        backgroundColor = theme.base
        let b = theme.base
        veil.colors = [b.withAlphaComponent(theme.dark ? 0.35 : 0.65).cgColor,
                       b.withAlphaComponent(theme.dark ? 0.15 : 0.35).cgColor,
                       b.withAlphaComponent(theme.dark ? 0.55 : 0.70).cgColor]
        veil.locations = [0, 0.45, 1]
        let animate = s.backgroundOn && window != nil
        if animate && link == nil {
            let l = CADisplayLink(target: self, selector: #selector(tick))
            l.preferredFramesPerSecond = s.lite ? 15 : 30
            l.add(to: .main, forMode: .common)
            link = l
        } else if !animate {
            link?.invalidate(); link = nil
        }
        link?.preferredFramesPerSecond = s.lite ? 15 : 30
        renderFrame()
    }

    @objc private func tick() { renderFrame() }

    private func renderFrame() {
        let s = Settings.shared, theme = Theme.current
        let on = s.backgroundOn
        let t = on ? (CACurrentMediaTime() - startTime) * 1000 : 2600
        let energy: Double
        if s.reactive && on {
            energy = musicEnergy?() ?? STGBackgroundView.simulatedBeat(t)
        } else {
            energy = 0
        }
        let strength = (theme.dark ? 0.75 : 0.5) * s.level
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, g) in columns.enumerated() {
            var x = s.animation.value(i, t)
            if s.reactive && on {
                x = min(max(x * (0.45 + 0.7 * energy) + 0.35 * energy * (1 - abs(Double(i) - 5.5) / 6), 0), 1)
            }
            let c = s.palette.color(CGFloat(0.35 + 0.65 * x))
            g.colors = [c.withAlphaComponent(0).cgColor, c.cgColor, c.withAlphaComponent(0).cgColor]
            g.opacity = Float(strength * (on ? 0.25 + 0.75 * x : 0.35))
        }
        CATransaction.commit()
    }

    /// Golpe simulado a 120 BPM (vista previa del modo reactivo).
    static func simulatedBeat(_ t: Double) -> Double {
        exp(-(t.truncatingRemainder(dividingBy: 500) / 500) * 5) * (0.7 + 0.3 * abs(sin(t / 2000)))
    }
}
