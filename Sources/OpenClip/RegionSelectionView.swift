import AppKit

/// Drag-to-select view. Calls `onSelect` with the cropped snip when the user releases the mouse.
final class RegionSelectionView: FrozenScreenView {
    var onSelect: ((Snip) -> Void)?

    private let sizeBadge = BadgeView()
    private let hintBadge = BadgeView()
    private var anchor: CGPoint?
    private var selection: CGRect = .zero

    init(capture: DisplayCapture) {
        super.init(capture: capture)
        sizeBadge.isHidden = true
        hintBadge.text = "Drag to select an area  ·  Esc to cancel"
        addSubview(sizeBadge)
        addSubview(hintBadge)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    override func layout() {
        super.layout()
        hintBadge.setFrameOrigin(NSPoint(x: bounds.midX - hintBadge.frame.width / 2,
                                         y: bounds.maxY - 90))
        refresh()
    }

    override func mouseDown(with event: NSEvent) {
        anchor = convert(event.locationInWindow, from: nil)
        selection = .zero
        hintBadge.isHidden = true
        refresh()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let anchor else { return }
        selection = SelectionGeometry.rect(from: anchor, to: convert(event.locationInWindow, from: nil), within: bounds)
        refresh()
    }

    override func mouseUp(with event: NSEvent) {
        guard anchor != nil else { return }
        anchor = nil
        let pixels = pixelRect
        if pixels.width >= 3, pixels.height >= 3, let snip = capture.snip.cropped(to: pixels) {
            onSelect?(snip)
        } else {
            selection = .zero
            hintBadge.isHidden = false
            refresh()
        }
    }

    private var pixelRect: CGRect {
        SelectionGeometry.pixelRect(for: selection, viewSize: bounds.size,
                                    imageWidth: capture.snip.image.width, imageHeight: capture.snip.image.height)
    }

    private func refresh() {
        setHighlight(selection.isEmpty ? nil : selection)

        sizeBadge.isHidden = selection.isEmpty
        guard !selection.isEmpty else { return }
        let pixels = pixelRect
        sizeBadge.text = "\(Int(pixels.width)) × \(Int(pixels.height))"
        let y = selection.minY - sizeBadge.frame.height - 6
        sizeBadge.setFrameOrigin(NSPoint(x: min(max(selection.minX, 4), bounds.maxX - sizeBadge.frame.width - 4),
                                         y: y < 4 ? min(selection.maxY + 6, bounds.maxY - sizeBadge.frame.height - 4) : y))
    }
}
