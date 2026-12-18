import AppKit

/// Builds the one custom view AgenticBAR adds to the system tray. It is a
/// standard NSButton created with Apple's Touch Bar convenience initializer;
/// only its SF Symbol image and state tint are customized.
public enum TrayButtonFactory {
    public static let buttonSize = NSSize(width: 64, height: 30)

    public static func makeButton(target: AnyObject?, action: Selector?) -> NSButton {
        let initialAppearance = TrayButtonAppearance(
            tintStyle: .inactive,
            opacity: 0.52,
            badgeCount: nil,
            pulse: false,
            accessibilityLabel: "Devin"
        )
        let button = NSButton(image: image(for: initialAppearance), target: target, action: action)
        button.imagePosition = .imageOnly
        // Control Strip owns the item width and imposes its own leading and
        // trailing constraints. A fixed-width constraint here was not a larger
        // hit target; it only produced an unavoidable Auto Layout conflict
        // that AppKit resolved by breaking our width constraint.
        button.setAccessibilityLabel("Devin")
        return button
    }

    public static func apply(_ appearance: TrayButtonAppearance, to button: NSButton) {
        button.image = image(for: appearance)
        button.setAccessibilityLabel(appearance.accessibilityLabel)
    }

    public static func image(for appearance: TrayButtonAppearance) -> NSImage {
        let canvasSize = NSSize(width: 28, height: 20)
        let tint = color(for: appearance.tintStyle)
        let badgeCount = appearance.badgeCount

        let image = NSImage(size: canvasSize, flipped: false) { rect in
            guard drawSymbol(tint: tint, in: rect) else { return false }

            if let badgeCount {
                drawBadge(count: badgeCount, in: rect)
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    public static func color(for style: TrayTintStyle) -> NSColor {
        switch style {
        case .inactive: return .secondaryLabelColor
        case .active: return .systemBlue
        case .attention: return .systemOrange
        }
    }

    /// Same constellation as the app icon, in a y-up coordinate space.
    /// Hub, left, right, upper, lower.
    private static let markNodes: [(CGFloat, CGFloat, CGFloat)] = [
        (0.00, -0.02, 1.00),
        (-0.62, -0.02, 0.72),
        (0.64, -0.10, 0.72),
        (-0.22, 0.58, 0.62),
        (0.24, -0.62, 0.62)
    ]
    private static let markLinks = [(0, 1), (0, 2), (0, 3), (0, 4), (1, 3)]

    private static func drawSymbol(tint: NSColor, in rect: NSRect) -> Bool {
        let scale: CGFloat = 9
        let center = NSPoint(x: rect.midX - 2, y: rect.midY)
        let points: [NSPoint] = markNodes.map { node in
            NSPoint(x: center.x + node.0 * scale, y: center.y + node.1 * scale)
        }
        let line = NSBezierPath()
        line.lineWidth = 1.6
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        for link in markLinks {
            line.move(to: points[link.0])
            line.line(to: points[link.1])
        }
        tint.setStroke()
        line.stroke()
        tint.setFill()
        for (index, point) in points.enumerated() {
            let radius = max(1.5, markNodes[index].2 * scale * 0.2)
            NSBezierPath(ovalIn: NSRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)).fill()
        }
        return true
    }

    private static func drawBadge(count: Int, in rect: NSRect) {
        let badgeDiameter: CGFloat = 10
        let badgeRect = NSRect(
            x: rect.maxX - badgeDiameter,
            y: rect.maxY - badgeDiameter,
            width: badgeDiameter,
            height: badgeDiameter
        )
        NSColor.systemRed.setFill()
        NSBezierPath(ovalIn: badgeRect).fill()

        let text = count > 9 ? "9+" : String(count)
        let font = NSFont.systemFont(ofSize: 6.8, weight: .bold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let textSize = attributed.size()
        let textRect = NSRect(
            x: badgeRect.midX - textSize.width / 2,
            y: badgeRect.midY - textSize.height / 2 - 0.2,
            width: textSize.width,
            height: textSize.height
        )
        attributed.draw(in: textRect)
    }
}
