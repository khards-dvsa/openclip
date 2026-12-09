import AppKit

/// Small rounded label drawn over the overlay (size readout, hint).
final class BadgeView: NSView {
    private let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)

    var text = "" {
        didSet {
            let size = (text as NSString).size(withAttributes: [.font: font])
            setFrameSize(NSSize(width: ceil(size.width) + 18, height: ceil(size.height) + 8))
            needsDisplay = true
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.78).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        (text as NSString).draw(at: NSPoint(x: (bounds.width - size.width) / 2,
                                            y: (bounds.height - size.height) / 2),
                                withAttributes: attrs)
    }
}
