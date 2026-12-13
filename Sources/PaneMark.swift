import AppKit

/// Shared, top-left origin artwork for the Dock and the Tiling sidebar item.
enum PaneMark {
    static func panes(in rect: CGRect) -> [CGRect] {
        let w = rect.width / 4, h = rect.height / 4
        return [(0,0,1,2), (1,0,1,1), (1,1,1,1), (2,0,2,2), (0,2,2,2), (2,2,2,2)].map { x,y,width,height in
            CGRect(x: rect.minX + CGFloat(x)*w, y: rect.minY + CGFloat(y)*h,
                   width: CGFloat(width)*w, height: CGFloat(height)*h)
        }
    }

    static func draw(in rect: CGRect, stroke: NSColor, fill: NSColor?, line: CGFloat, gap: CGFloat, radius: CGFloat) {
        stroke.setStroke()
        fill?.setFill()
        for pane in panes(in: rect) {
            let bounds = pane.insetBy(dx: (line + gap)/2, dy: (line + gap)/2)
            let path = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
            if fill != nil { path.fill() }
            path.lineWidth = line
            path.stroke()
        }
    }

    static func sidebarIcon() -> NSImage {
        let icon = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { bounds in
            // Share the edges at this scale so the two smallest panes stay open.
            draw(in: bounds.insetBy(dx: 0.5, dy: 0.5), stroke: .black, fill: nil,
                 line: 1, gap: -1, radius: 1.25)
            return true
        }
        icon.isTemplate = true
        return icon
    }
}
