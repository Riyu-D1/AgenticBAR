import AppKit

/// The packaged app uses the template node mark copied into the bundle.
/// `swift run` has no app bundle, so it falls back to an SF Symbol.
enum MenuBarArtwork {
    static func image(attention: Bool, error: Bool) -> NSImage? {
        if error { return templateSymbol("xmark.octagon") }
        if attention { return templateSymbol("exclamationmark.circle") }
        return bundledTemplate() ?? templateSymbol("circle.hexagongrid")
    }

    private static func bundledTemplate() -> NSImage? {
        guard let image = NSImage(named: "MenuBarIcon")?.copy() as? NSImage else { return nil }
        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        return image
    }

    private static func templateSymbol(_ name: String) -> NSImage? {
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: "AgenticBAR") else { return nil }
        let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        let image = base.withSymbolConfiguration(configuration) ?? base
        image.isTemplate = true
        return image
    }
}
