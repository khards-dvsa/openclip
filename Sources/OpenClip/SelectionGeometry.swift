import CoreGraphics

enum SelectionGeometry {
    /// Rectangle spanned by two points, clamped to `bounds`.
    static func rect(from a: CGPoint, to b: CGPoint, within bounds: CGRect) -> CGRect {
        func clamp(_ p: CGPoint) -> CGPoint {
            CGPoint(x: min(max(p.x, bounds.minX), bounds.maxX),
                    y: min(max(p.y, bounds.minY), bounds.maxY))
        }
        let a = clamp(a), b = clamp(b)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    /// Converts a frame in display coordinates (origin top-left of the primary display, y down)
    /// into AppKit screen coordinates (origin bottom-left of the primary display, y up).
    static func appKitFrame(fromDisplayFrame frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryScreenHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    /// Converts a selection in view points (origin bottom-left) into a pixel crop
    /// rect for an image of the given size (origin top-left).
    static func pixelRect(for selection: CGRect, viewSize: CGSize, imageWidth: Int, imageHeight: Int) -> CGRect {
        guard viewSize.width > 0, viewSize.height > 0 else { return .zero }
        let sx = CGFloat(imageWidth) / viewSize.width
        let sy = CGFloat(imageHeight) / viewSize.height
        let raw = CGRect(x: selection.minX * sx,
                         y: (viewSize.height - selection.maxY) * sy,
                         width: selection.width * sx,
                         height: selection.height * sy)
        let clipped = raw.integral.intersection(CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))
        return clipped.isNull ? .zero : clipped
    }
}
