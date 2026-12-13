import AppKit

// The icon document owns the outer mask. Paint right through its corners so
// the system never scales a pre-rounded icon onto a second, pale background.
@main
enum RenderIcon {
    static func main() throws {
        precondition(CommandLine.arguments.count == 2, "Expected a destination PNG path")
        let pixels = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: pixels)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.translateBy(x: 0, y: 1024)
        context.cgContext.scaleBy(x: 1, y: -1)
        NSGradient(starting: NSColor(srgbRed: 0.105, green: 0.12, blue: 0.13, alpha: 1),
                   ending: NSColor(srgbRed: 0.065, green: 0.08, blue: 0.095, alpha: 1))!
            .draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024), angle: 90)
        PaneMark.draw(in: CGRect(x: 84, y: 136, width: 856, height: 752),
                      stroke: NSColor(srgbRed: 0, green: 0.46, blue: 1, alpha: 1),
                      fill: NSColor(srgbRed: 0.04, green: 0.17, blue: 0.29, alpha: 1),
                      line: 15, gap: 9, radius: 38)
        NSGraphicsContext.restoreGraphicsState()
        try pixels.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)
    }
}
