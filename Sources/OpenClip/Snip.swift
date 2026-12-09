import AppKit

/// A captured image. `scale` is pixels per point, so Retina captures keep their logical size.
struct Snip {
    let image: CGImage
    let scale: CGFloat

    var pointSize: NSSize {
        NSSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
    }

    var nsImage: NSImage { NSImage(cgImage: image, size: pointSize) }

    /// Crops to a pixel rect and copies the pixels so the full-screen source can be freed.
    func cropped(to pixelRect: CGRect) -> Snip? {
        guard let sub = image.cropping(to: pixelRect) else { return nil }
        return Snip(image: sub.detachedCopy() ?? sub, scale: scale)
    }

    private var bitmap: NSBitmapImageRep {
        let rep = NSBitmapImageRep(cgImage: image)
        rep.size = pointSize
        return rep
    }

    func pngData() -> Data? { bitmap.representation(using: .png, properties: [:]) }

    func jpegData(quality: Double = 0.92) -> Data? {
        bitmap.representation(using: .jpeg, properties: [.compressionFactor: quality])
    }
}

private extension CGImage {
    func detachedCopy() -> CGImage? {
        let space = colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        ctx.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }
}
