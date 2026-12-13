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
        let canvas = NSRect(x: 0, y: 0, width: 1024, height: 1024)
        let glacier = NSGradient(colors: [
            NSColor(srgbRed: 242/255, green: 253/255, blue: 1, alpha: 1),
            NSColor(srgbRed: 145/255, green: 222/255, blue: 1, alpha: 1),
            NSColor(srgbRed: 73/255, green: 133/255, blue: 239/255, alpha: 1)
        ])!
        glacier.draw(from: CGPoint(x: 195, y: 0), to: CGPoint(x: 829, y: canvas.height),
                     options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
        PaneMark.drawArtwork(center: CGPoint(x: canvas.midX, y: canvas.midY), side: canvas.width)
        NSGraphicsContext.restoreGraphicsState()
        try pixels.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)
    }
}
