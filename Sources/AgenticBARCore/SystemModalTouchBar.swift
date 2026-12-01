import AppKit
import ObjectiveC

/// Runtime-only access to the same system tray and system-modal Touch Bar
/// mechanisms used by MTMR and Pock. Every selector and private-framework
/// symbol is looked up defensively: if Apple removes one, AgenticBAR simply
/// leaves the real Control Strip untouched instead of crashing.
enum SystemModalTouchBar {
    static let trayItemIdentifier = NSTouchBarItem.Identifier("dev.agenticbar.controlstrip")

    private static let addTrayItemSelector = NSSelectorFromString("addSystemTrayItem:")
    private static let removeTrayItemSelector = NSSelectorFromString("removeSystemTrayItem:")
    private static let presentSelector =
        NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
    private static let dismissSelector = NSSelectorFromString("dismissSystemModalTouchBar:")

    private static let dfrHandle = dlopen(
        "/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation",
        RTLD_NOW
    )

    private typealias ControlStripPresenceFunc = @convention(c) (NSString, Bool) -> Void
    private typealias CloseBoxFunc = @convention(c) (Bool) -> Void
    private typealias AddTrayItemFunc = @convention(c) (AnyClass, Selector, NSTouchBarItem) -> Void
    private typealias RemoveTrayItemFunc = @convention(c) (AnyClass, Selector, NSTouchBarItem) -> Void
    private typealias PresentModalFunc = @convention(c) (AnyClass, Selector, NSTouchBar, Int64, NSString?) -> Void
    private typealias DismissModalFunc = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void

    static var isSupported: Bool {
        supportsSystemTray && supportsSystemModal
    }

    static var supportsSystemTray: Bool {
        class_getClassMethod(NSTouchBarItem.self, addTrayItemSelector) != nil
            && class_getClassMethod(NSTouchBarItem.self, removeTrayItemSelector) != nil
            && dfrSymbol("DFRElementSetControlStripPresenceForIdentifier") != nil
    }

    static var supportsSystemModal: Bool {
        class_getClassMethod(NSTouchBar.self, presentSelector) != nil
            && class_getClassMethod(NSTouchBar.self, dismissSelector) != nil
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        guard let method = class_getClassMethod(NSTouchBarItem.self, addTrayItemSelector) else { return }
        let function = unsafeBitCast(method_getImplementation(method), to: AddTrayItemFunc.self)
        function(NSTouchBarItem.self, addTrayItemSelector, item)
    }

    static func removeSystemTrayItem(_ item: NSTouchBarItem) {
        guard let method = class_getClassMethod(NSTouchBarItem.self, removeTrayItemSelector) else { return }
        let function = unsafeBitCast(method_getImplementation(method), to: RemoveTrayItemFunc.self)
        function(NSTouchBarItem.self, removeTrayItemSelector, item)
    }

    static func setControlStripPresence(_ present: Bool) {
        guard let symbol = dfrSymbol("DFRElementSetControlStripPresenceForIdentifier") else { return }
        let function = unsafeBitCast(symbol, to: ControlStripPresenceFunc.self)
        function(trayItemIdentifier.rawValue as NSString, present)
    }

    static func showsNativeCloseBox(_ visible: Bool) {
        guard let symbol = dfrSymbol("DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        let function = unsafeBitCast(symbol, to: CloseBoxFunc.self)
        function(visible)
    }

    static func present(_ bar: NSTouchBar, placement: Int64 = 1) {
        guard let method = class_getClassMethod(NSTouchBar.self, presentSelector) else { return }
        let function = unsafeBitCast(method_getImplementation(method), to: PresentModalFunc.self)
        function(
            NSTouchBar.self,
            presentSelector,
            bar,
            placement,
            trayItemIdentifier.rawValue as NSString
        )
    }

    static func dismiss(_ bar: NSTouchBar) {
        guard let method = class_getClassMethod(NSTouchBar.self, dismissSelector) else { return }
        let function = unsafeBitCast(method_getImplementation(method), to: DismissModalFunc.self)
        function(NSTouchBar.self, dismissSelector, bar)
    }

    private static func dfrSymbol(_ name: String) -> UnsafeMutableRawPointer? {
        guard let dfrHandle else { return nil }
        return dlsym(dfrHandle, name)
    }
}
