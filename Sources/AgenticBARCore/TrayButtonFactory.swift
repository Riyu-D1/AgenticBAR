import AppKit

/// Builds the one custom view AgenticBAR adds to the system tray. It is a
/// standard NSButton created with Apple's Touch Bar convenience initializer;
/// only its SF Symbol image and state tint are customized.
public final class TrayPressButton: NSButton {
    public var onTap: (() -> Void)?
    public var onPeekStart: (() -> Void)?
    public var onPeekEnd: (() -> Void)?

    private var holdTimer: Timer?
    private var isPeeking = false

    public override func mouseDown(with event: NSEvent) {
        isPeeking = false
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.isPeeking = true
            self.onPeekStart?()
        }
        super.mouseDown(with: event)
    }

    public override func mouseUp(with event: NSEvent) {
        holdTimer?.invalidate()
        holdTimer = nil
        let wasPeeking = isPeeking
        isPeeking = false
        super.mouseUp(with: event)
        if wasPeeking {
            onPeekEnd?()
        } else if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onTap?()
        }
    }
}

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
        let button = TrayPressButton(image: image(for: initialAppearance), target: target, action: action)
        if action == nil { button.action = nil }
        button.imagePosition = .imageOnly
        button.widthAnchor.constraint(equalToConstant: buttonSize.width).isActive = true
        button.heightAnchor.constraint(equalToConstant: buttonSize.height).isActive = true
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

    private static func drawSymbol(tint: NSColor, in rect: NSRect) -> Bool {
        guard let symbol = symbolImage(for: tint) else { return false }
        let symbolRect = NSRect(
            x: rect.minX,
            y: rect.minY + 0.5,
            width: min(21, rect.width),
            height: min(19, rect.height)
        )
        symbol.draw(in: symbolRect)
        return true
    }

    private static func symbolImage(for tint: NSColor) -> NSImage? {
        let names = ["circle.hexagongrid", "hexagon.fill", "terminal.fill"]
        for name in names {
            guard let base = NSImage(systemSymbolName: name, accessibilityDescription: "Devin") else { continue }
            if #available(macOS 12.0, *) {
                let size = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
                let palette = NSImage.SymbolConfiguration(paletteColors: [tint])
                if let configured = base.withSymbolConfiguration(size.applying(palette)) {
                    return configured
                }
            }
            return base
        }
        return nil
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
