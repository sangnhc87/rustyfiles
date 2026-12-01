import AppKit

/// Stand-in for NSGlassEffectView (macOS 26) on macOS 15: a rounded blur view.
@MainActor
class CompatGlassView: NSVisualEffectView {
    enum Style { case regular, clear }

    var style: Style = .regular { didSet { apply() } }
    var cornerRadius: CGFloat = 0 { didSet { apply() } }
    var contentView: NSView? {
        didSet {
            oldValue?.removeFromSuperview()
            guard let contentView else { return }
            contentView.frame = bounds
            contentView.autoresizingMask = [.width, .height]
            addSubview(contentView)
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        apply()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func apply() {
        material = style == .clear ? .selection : .sidebar
        blendingMode = style == .clear ? .withinWindow : .behindWindow
        isEmphasized = false
        state = .followsWindowActiveState
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.masksToBounds = true
    }
}
