import AppKit

/// The only private Touch Bar surface in the app, isolated to this one file.
/// NSTouchBar itself is public AppKit API, but Apple never provided a public
/// way for a background accessory to present it system-modally. The selectors
/// below are looked up at runtime; if they disappear, AgenticBAR degrades to
/// doing nothing instead of crashing or changing Control Strip settings.
enum SystemModalTouchBar {
    private static let presentSelector =
        NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
    private static let dismissSelector =
        NSSelectorFromString("dismissSystemModalTouchBar:")

    static var isSupported: Bool {
        (NSTouchBar.self as AnyObject).responds(to: presentSelector)
    }

    static func present(_ bar: NSTouchBar) {
        guard isSupported else { return }
        _ = (NSTouchBar.self as AnyObject).perform(presentSelector, with: bar, with: nil)
    }

    static func dismiss(_ bar: NSTouchBar) {
        guard (NSTouchBar.self as AnyObject).responds(to: dismissSelector) else { return }
        _ = (NSTouchBar.self as AnyObject).perform(dismissSelector, with: bar)
    }
}
