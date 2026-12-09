import AppKit

/// A frozen screenshot of one display, dimmed except for an optional highlighted rectangle.
class FrozenScreenView: NSView {
    let capture: DisplayCapture

    private let imageLayer = CALayer()
    private let dimLayer = CAShapeLayer()
    private let borderLayer = CAShapeLayer()
    private var highlight: CGRect?

    init(capture: DisplayCapture, borderColor: NSColor = .white, borderWidth: CGFloat = 1) {
        self.capture = capture
        super.init(frame: NSRect(origin: .zero, size: capture.screen.frame.size))
        wantsLayer = true

        imageLayer.contents = capture.snip.image
        imageLayer.contentsGravity = .resize
        dimLayer.fillColor = NSColor.black.withAlphaComponent(0.4).cgColor
        dimLayer.fillRule = .evenOdd
        borderLayer.fillColor = nil
        borderLayer.strokeColor = borderColor.cgColor
        borderLayer.lineWidth = borderWidth
        layer?.addSublayer(imageLayer)
        layer?.addSublayer(dimLayer)
        layer?.addSublayer(borderLayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageLayer.frame = bounds
        dimLayer.frame = bounds
        borderLayer.frame = bounds
        CATransaction.commit()
        applyHighlight()
    }

    /// Un-dims `rect` (in view coordinates) and outlines it. Pass nil to dim the whole screen.
    func setHighlight(_ rect: CGRect?) {
        highlight = rect
        applyHighlight()
    }

    private func applyHighlight() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let path = CGMutablePath()
        path.addRect(bounds)
        if let highlight { path.addRect(highlight) }
        dimLayer.path = path
        borderLayer.path = highlight.map { CGPath(rect: $0, transform: nil) }
        CATransaction.commit()
    }
}
