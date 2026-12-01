import AppKit

/// The coloured look of this local build: the aurora behind the window, the gradient
/// selection and the colour chips behind the sidebar icons.

/// Soft colour clouds behind the whole window. Drawn once per size, so it costs nothing
/// while scrolling.
@MainActor
final class AuroraView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: .rfSettingsChanged, object: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func redraw() { needsDisplay = true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        // Black (OLED) stays black
        if AppSettings.theme == .black { return }
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        Palette.hex(dark ? 0x15122B : 0xF4F2FF).setFill()
        bounds.fill()
        let w = bounds.width, h = bounds.height
        let reach = max(w, h)
        let clouds: [(UInt32, CGFloat, CGFloat, CGFloat)] = [
            (0x7C5CFF, 0.02, 0.00, 0.62),
            (0xFF6FB5, 0.00, 1.02, 0.55),
            (0x22D3EE, 1.00, 0.00, 0.55),
            (0xFFB454, 1.00, 1.00, 0.42),
        ]
        for (color, x, y, radius) in clouds {
            let c = Palette.hex(color, dark ? 0.38 : 0.42)
            let center = NSPoint(x: w * x, y: h * y)
            NSGradient(starting: c, ending: c.withAlphaComponent(0))?
                .draw(fromCenter: center, radius: 0, toCenter: center, radius: reach * radius, options: [])
        }
    }
}

enum Vivid {
    /// A selected row: the accent fading into pink, with a fine outline.
    @MainActor
    static func selection(in r: NSRect, radius: CGFloat, accent: NSColor, strength: CGFloat = 1) {
        let path = NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        let end = accent.blended(withFraction: 0.65, of: Palette.hex(0xFF6FB5)) ?? accent
        NSGradient(starting: accent.withAlphaComponent(0.30 * strength), ending: end.withAlphaComponent(0.16 * strength))?
            .draw(in: path, angle: 0)
        accent.withAlphaComponent(0.45 * strength).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private static let colors: [String: (UInt32, UInt32)] = [
        "house": (0x6EA8FF, 0x3563E9), "app-window-mac": (0xA78BFA, 0x7C3AED), "library": (0xFBBF24, 0xD97706),
        "place-desktop": (0x38BDF8, 0x0284C7), "place-downloads": (0x34D399, 0x059669),
        "place-documents": (0xFB923C, 0xEA580C), "place-pictures": (0xF472B6, 0xDB2777),
        "place-music": (0xFB7185, 0xE11D48), "place-movies": (0xC084FC, 0x9333EA),
        "place-home": (0x6EA8FF, 0x3563E9), "folder": (0x7DD3FC, 0x0EA5E9), "cloud": (0x67E8F9, 0x0891B2),
        "hard-drive": (0x94A3B8, 0x475569), "server": (0x94A3B8, 0x475569), "trash": (0xA8A29E, 0x57534E),
        "settings": (0x9CA3AF, 0x4B5563),
    ]

    /// The Home page's names for the same places.
    private static let aliases: [String: String] = [
        "monitor": "place-desktop", "download": "place-downloads", "file-text": "place-documents",
        "image": "place-pictures", "music": "place-music", "video": "place-movies",
    ]

    /// An icon in white on a rounded colour chip (the sidebar's 22 pt, Home's 36 pt).
    @MainActor
    static func chip(_ icon: String, in r: NSRect, side: CGFloat = 22) {
        let (top, bottom) = colors[aliases[icon] ?? icon] ?? (0x818CF8, 0x4F46E5)
        let box = NSRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
        let corner = side * 0.29, inset = side * 0.18
        NSGradient(starting: Palette.hex(top), ending: Palette.hex(bottom))?
            .draw(in: NSBezierPath(roundedRect: box, xRadius: corner, yRadius: corner), angle: 90)
        Draw.icon(icon, in: box.insetBy(dx: inset, dy: inset), size: side - inset * 2, color: .white)
    }
}
