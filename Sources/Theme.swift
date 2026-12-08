import UIKit

/// Ajustes de apariencia guardados en el dispositivo. Al cambiar cualquiera se avisa con `Settings.changed`.
final class Settings {
    static let shared = Settings()
    static let changed = Notification.Name("MusicVoxSettingsChanged")

    private let d = UserDefaults.standard

    /// Equipos con 1 GB de RAM o menos (iPhone 6, iPad mini 2) arrancan en modo ligero.
    static let isLowEndDevice: Bool = ProcessInfo.processInfo.physicalMemory <= 1_200_000_000

    private init() {
        d.register(defaults: [
            "dark": true, "bgOn": true, "react": false, "level": 0.7,
            "palette": "SUNSET", "coverColors": false, "animation": "AURORA", "lite": Settings.isLowEndDevice
        ])
    }

    var dark: Bool { get { d.bool(forKey: "dark") } set { d.set(newValue, forKey: "dark"); notify() } }
    /// Fondo: nada, animación o la portada de la canción con desenfoque.
    var backgroundMode: BackgroundMode {
        get {
            if let r = d.string(forKey: "bgMode"), let m = BackgroundMode(rawValue: r) { return m }
            return d.bool(forKey: "bgOn") ? .animation : .none
        }
        set { d.set(newValue.rawValue, forKey: "bgMode"); d.set(newValue == .animation, forKey: "bgOn"); notify() }
    }
    var backgroundOn: Bool { backgroundMode == .animation }
    /// El fondo animado toma los colores de la carátula que suena en lugar de la paleta.
    var coverColors: Bool { get { d.bool(forKey: "coverColors") } set { d.set(newValue, forKey: "coverColors"); notify() } }
    var reactive: Bool { get { d.bool(forKey: "react") } set { d.set(newValue, forKey: "react"); notify() } }
    var level: Double { get { d.double(forKey: "level") } set { d.set(newValue, forKey: "level"); notify() } }
    var lite: Bool { get { d.bool(forKey: "lite") } set { d.set(newValue, forKey: "lite"); notify() } }
    var palette: STGPalette {
        get { STGPalette(rawValue: d.string(forKey: "palette") ?? "") ?? .sunset }
        set { d.set(newValue.rawValue, forKey: "palette"); notify() }
    }
    var animation: STGAnimation {
        get { STGAnimation(rawValue: d.string(forKey: "animation") ?? "") ?? .aurora }
        set { d.set(newValue.rawValue, forKey: "animation"); notify() }
    }

    private func notify() { NotificationCenter.default.post(name: Settings.changed, object: nil) }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// Colores de la interfaz según el tema claro u oscuro. El acento no cambia entre temas.
struct Theme {
    let dark: Bool
    static var current: Theme { Theme(dark: Settings.shared.dark) }

    static let accent = UIColor(hex: 0xFF7A59)
    var accentText: UIColor { dark ? Theme.accent : UIColor(hex: 0xB8451F) }
    var base: UIColor { dark ? UIColor(hex: 0x0B0B0D) : UIColor(hex: 0xEEEEF2) }
    var fg: UIColor { dark ? UIColor(hex: 0xF4F4F5) : UIColor(hex: 0x111114) }
    var fg2: UIColor { dark ? UIColor(hex: 0xB9B9C2) : UIColor(hex: 0x45454F) }
    var fg3: UIColor { dark ? UIColor(hex: 0x8E8E98) : UIColor(hex: 0x5F5F69) }
    var glassTint: UIColor { dark ? UIColor(white: 1, alpha: 0.08) : UIColor(white: 1, alpha: 0.45) }
    var glassSolid: UIColor { dark ? UIColor(hex: 0x1A1A1F, alpha: 0.86) : UIColor(hex: 0xFFFFFF, alpha: 0.82) }
    var glass2: UIColor { dark ? UIColor(white: 1, alpha: 0.12) : UIColor(white: 1, alpha: 0.75) }
    var line: UIColor { dark ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 0, alpha: 0.10) }
    var track: UIColor { dark ? UIColor(white: 1, alpha: 0.18) : UIColor(white: 0, alpha: 0.14) }
    var blurStyle: UIBlurEffect.Style { dark ? .dark : .extraLight }
    var statusBar: UIStatusBarStyle { dark ? .lightContent : .default }
}

enum Fonts {
    static func title(_ size: CGFloat) -> UIFont { UIFont.systemFont(ofSize: size, weight: .bold) }
    static func body(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont { UIFont.systemFont(ofSize: size, weight: weight) }
}


enum BackgroundMode: String, CaseIterable {
    case none, animation, cover
    var title: String {
        switch self {
        case .none: return "Nada"
        case .animation: return "Animación"
        case .cover: return "Portada"
        }
    }
    var detail: String {
        switch self {
        case .none: return "Solo el color del tema. Gasta menos batería."
        case .animation: return "Luces en movimiento con la paleta y animación elegidas."
        case .cover: return "La portada de la canción que suena, desenfocada y en movimiento lento."
        }
    }
}
