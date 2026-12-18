import AppKit

/// Menu-bar artwork. The mark is drawn into a template image so a missing or
/// blank bundled PNG cannot leave the status item invisible. Attention and
/// error keep distinct SF Symbols.
enum MenuBarArtwork {
    static func image(attention: Bool, error: Bool) -> NSImage? {
        if error { return templateSymbol("xmark.octagon") }
        if attention { return templateSymbol("exclamationmark.circle") }
        return markImage() ?? templateSymbol("circle.hexagongrid")
    }

    /// Hub, left, right, upper, lower, in a y-up space. Same constellation as
    /// the Touch Bar button, sized to fill a menu-bar slot.
    private static let markNodes: [(CGFloat, CGFloat, CGFloat)] = [
        (0.00, -0.02, 1.00),
        (-0.62, -0.02, 0.72),
        (0.64, -0.10, 0.72),
        (-0.22, 0.58, 0.62),
        (0.24, -0.62, 0.62)
    ]
    private static let markLinks = [(0, 1), (0, 2), (0, 3), (0, 4), (1, 3)]

    private static func markImage() -> NSImage? {
        let canvas = NSSize(width: 18, height: 18)
        let image = NSImage(size: canvas, flipped: false) { rect in
            let scale = min(rect.width, rect.height) * 0.62
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let points: [NSPoint] = markNodes.map { node in
                NSPoint(x: center.x + node.0 * scale, y: center.y + node.1 * scale)
            }
            let line = NSBezierPath()
            line.lineWidth = max(1.35, scale * 0.16)
            line.lineCapStyle = .round
            line.lineJoinStyle = .round
            for link in markLinks {
                line.move(to: points[link.0])
                line.line(to: points[link.1])
            }
            NSColor.black.setStroke()
            line.stroke()
            NSColor.black.setFill()
            for (index, point) in points.enumerated() {
                let radius = max(1.35, markNodes[index].2 * scale * 0.22)
                NSBezierPath(ovalIn: NSRect(
                    x: point.x - radius,
                    y: point.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func templateSymbol(_ name: String) -> NSImage? {
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: "AgenticBAR") else { return nil }
        let configuration = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        let image = base.withSymbolConfiguration(configuration) ?? base
        image.isTemplate = true
        return image
    }
}
