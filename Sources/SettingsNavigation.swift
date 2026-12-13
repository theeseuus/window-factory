import AppKit

@MainActor
final class SettingsNavigation: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    enum Pane: String, CaseIterable {
        case general = "General", shortcuts = "Shortcuts", applications = "Applications"
        case layouts = "Layouts", tiling = "Tiling", about = "About"

        private static func applicationsIcon() -> NSImage {
            let icon = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { _ in
                let strokes = NSBezierPath()
                strokes.lineCapStyle = .round
                strokes.lineWidth = 1.7
                for (a, b) in [(NSPoint(x: 11.5, y: 2), NSPoint(x: 5.2, y: 13)),
                               (NSPoint(x: 3.5, y: 16), NSPoint(x: 2.6, y: 17.6)),
                               (NSPoint(x: 8.5, y: 2), NSPoint(x: 10, y: 4.6)),
                               (NSPoint(x: 11.5, y: 7.4), NSPoint(x: 17.4, y: 17.6)),
                               (NSPoint(x: 1, y: 13), NSPoint(x: 12.5, y: 13)),
                               (NSPoint(x: 15, y: 13), NSPoint(x: 19, y: 13))] {
                    strokes.move(to: a)
                    strokes.line(to: b)
                }
                NSColor.black.setStroke()
                strokes.stroke()
                return true
            }
            icon.isTemplate = true
            return icon
        }

        var image: NSImage? {
            let symbol: String
            switch self {
            case .general: symbol = "gearshape"
            case .shortcuts: symbol = "keyboard"
            case .applications: return Self.applicationsIcon()
            case .layouts: symbol = "square.3.layers.3d"
            case .tiling: return PaneMark.sidebarIcon()
            case .about: symbol = "info.circle"
            }
            return NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 16, weight: .regular))
        }
    }

    let sidebar = NSTableView()
    let heading = NSTextField(labelWithString: "")
    let reference = NSButton(title: "Shortcut Reference", target: nil, action: nil)
    private let content = NSView()
    private var pages: [Pane: NSView] = [:]
    private(set) var panes: [Pane] = []
    private(set) var current: Pane?
    var willChange: (() -> Void)?
    var didChange: (() -> Void)?

    func install(in window: NSWindow) {
        let root = window.contentView!
        let rail = NSVisualEffectView()
        rail.material = .sidebar
        rail.blendingMode = .withinWindow
        let column = NSTableColumn(identifier: .init("pane"))
        column.resizingMask = .autoresizingMask
        sidebar.addTableColumn(column)
        sidebar.headerView = nil
        sidebar.backgroundColor = .clear
        sidebar.style = .plain
        sidebar.intercellSpacing = .zero
        sidebar.rowHeight = 36
        sidebar.allowsEmptySelection = false
        sidebar.allowsMultipleSelection = false
        sidebar.setAccessibilityLabel("Settings sections")
        sidebar.delegate = self
        sidebar.dataSource = self

        let header = NSView()
        heading.font = .systemFont(ofSize: 17, weight: .semibold)
        heading.setAccessibilityRole(NSAccessibility.Role(rawValue: "AXHeading"))
        reference.bezelStyle = .rounded
        reference.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: nil)
        reference.imagePosition = .imageLeading
        reference.imageHugsTitle = true

        let vertical = NSBox(), horizontal = NSBox()
        vertical.boxType = .separator
        horizontal.boxType = .separator
        for view in [rail, vertical, header, horizontal, content] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        let list = NSScrollView()
        list.drawsBackground = false
        list.automaticallyAdjustsContentInsets = false
        list.documentView = sidebar
        list.translatesAutoresizingMaskIntoConstraints = false
        rail.addSubview(list)
        for view in [heading, reference] {
            view.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(view)
        }
        NSLayoutConstraint.activate([
            rail.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            rail.topAnchor.constraint(equalTo: root.topAnchor),
            rail.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            rail.widthAnchor.constraint(equalToConstant: 176),
            list.leadingAnchor.constraint(equalTo: rail.leadingAnchor, constant: 8),
            list.trailingAnchor.constraint(equalTo: rail.trailingAnchor, constant: -8),
            list.topAnchor.constraint(equalTo: rail.topAnchor, constant: 56),
            list.bottomAnchor.constraint(equalTo: rail.bottomAnchor),
            vertical.leadingAnchor.constraint(equalTo: rail.trailingAnchor),
            vertical.topAnchor.constraint(equalTo: root.topAnchor),
            vertical.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            vertical.widthAnchor.constraint(equalToConstant: 1),
            header.leadingAnchor.constraint(equalTo: vertical.trailingAnchor),
            header.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            header.topAnchor.constraint(equalTo: root.topAnchor),
            header.heightAnchor.constraint(equalToConstant: 52),
            heading.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            heading.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            reference.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -20),
            reference.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            horizontal.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            horizontal.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            horizontal.topAnchor.constraint(equalTo: header.bottomAnchor),
            horizontal.heightAnchor.constraint(equalToConstant: 1),
            content.topAnchor.constraint(equalTo: horizontal.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])
        window.initialFirstResponder = sidebar
        window.autorecalculatesKeyViewLoop = true
    }

    func addPages(_ views: [Pane: NSView]) {
        pages.merge(views) { _, new in new }
        let selected = current ?? .general
        panes = Pane.allCases.filter { pages[$0] != nil }
        sidebar.reloadData()
        if let row = panes.firstIndex(of: selected) {
            sidebar.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            show(selected)
        }
    }

    func page(_ pane: Pane) -> NSView? { pages[pane] }

    private func show(_ pane: Pane) {
        guard let view = pages[pane], content.subviews.first !== view else { return }
        willChange?()
        content.subviews.first?.removeFromSuperview()
        current = pane
        heading.stringValue = pane.rawValue
        view.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: content.topAnchor),
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        didChange?()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { panes.count }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard panes.indices.contains(sidebar.selectedRow) else { return }
        show(panes[sidebar.selectedRow])
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = SettingsRow()
        view.about = panes[row] == .about
        return view
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        panes[row] == .about ? 52 : 38
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let pane = panes[row]
        let cell = SettingsCell()
        let symbol = NSImageView()
        symbol.image = pane.image
        symbol.contentTintColor = .labelColor
        symbol.imageScaling = .scaleProportionallyUpOrDown
        let title = NSTextField(labelWithString: pane.rawValue)
        title.font = .systemFont(ofSize: 14)
        cell.textField = title
        cell.imageView = symbol
        for child in [symbol, title] {
            child.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(child)
        }
        NSLayoutConstraint.activate([
            symbol.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 12),
            symbol.widthAnchor.constraint(equalToConstant: 21),
            symbol.heightAnchor.constraint(equalToConstant: 20),
            symbol.centerYAnchor.constraint(equalTo: cell.centerYAnchor, constant: pane == .about ? 7 : 0),
            title.leadingAnchor.constraint(equalTo: symbol.trailingAnchor, constant: 10),
            title.centerYAnchor.constraint(equalTo: symbol.centerYAnchor)
        ])
        return cell
    }
}

private final class SettingsCell: NSTableCellView {
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { imageView?.contentTintColor = backgroundStyle == .emphasized ? .white : .labelColor }
    }
}

private final class SettingsRow: NSTableRowView {
    var about = false
    override var interiorBackgroundStyle: NSView.BackgroundStyle { isSelected ? .emphasized : .normal }
    override func drawBackground(in dirtyRect: NSRect) {
        if about {
            NSColor.separatorColor.setFill()
            NSRect(x: 8, y: 7, width: bounds.width - 16, height: 1).fill()
        }
    }

    override func drawSelection(in dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0, dy: 1).divided(atDistance: 36, from: .maxYEdge).slice
        NSColor.controlAccentColor.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()
    }
}
