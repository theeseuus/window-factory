import AppKit

/// Only the running app's tile changes. Finder still uses the bundled icon.
final class DockTileView: NSView {
    override var isFlipped: Bool { true }

    static func install(on tile: NSDockTile) {
        tile.contentView = DockTileView(frame: NSRect(origin: .zero, size: tile.size))
        tile.display()
    }

    override func draw(_ dirtyRect: NSRect) {
        // At the 41 px reference size the face spans 35 px. Keep the artwork
        // on its original 33 px canvas, including when the Dock magnifies.
        let unit = min(bounds.width, bounds.height) / 41
        guard unit > 0 else { return }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let side = 35 * unit
        let face = NSRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        NSColor.black.setFill()
        NSBezierPath(roundedRect: face, xRadius: side * 0.237, yRadius: side * 0.237).fill()
        PaneMark.drawArtwork(center: center, side: 33 * unit)
    }
}
