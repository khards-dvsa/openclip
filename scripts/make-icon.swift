// Renders the OpenClip app icon into an .iconset directory.
// Usage: make-icon <output.iconset>
import AppKit

func render(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Draw in a 1024-unit space so every size is rendered as crisp vectors.
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(pixels) / 1024)
    transform.concat()

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(red: 0.31, green: 0.64, blue: 1.0, alpha: 1),
               ending: NSColor(red: 0.30, green: 0.27, blue: 0.95, alpha: 1))!
        .draw(in: tile, angle: -90)

    let selection = NSRect(x: 292, y: 330, width: 440, height: 364)

    // Dim everything except the selection, like the app's capture overlay.
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    let dim = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 1024, height: 1024))
    dim.append(NSBezierPath(rect: selection))
    dim.windingRule = .evenOdd
    NSColor.black.withAlphaComponent(0.38).setFill()
    dim.fill()
    NSGraphicsContext.restoreGraphicsState()

    let border = NSBezierPath(rect: selection)
    border.lineWidth = 14
    border.setLineDash([46, 30], count: 2, phase: 0)
    NSColor.white.setStroke()
    border.stroke()

    NSColor.white.setFill()
    for corner in [NSPoint(x: selection.minX, y: selection.minY), NSPoint(x: selection.maxX, y: selection.minY),
                   NSPoint(x: selection.minX, y: selection.maxY), NSPoint(x: selection.maxX, y: selection.maxY)] {
        NSBezierPath(ovalIn: NSRect(x: corner.x - 24, y: corner.y - 24, width: 48, height: 48)).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon <output.iconset>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    try render(pixels: base).write(to: outDir.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(pixels: base * 2).write(to: outDir.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
