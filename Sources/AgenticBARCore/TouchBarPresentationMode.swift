import CoreFoundation
import Foundation

/// The user-selected Touch Bar presentation mode, read the same way Pock does.
/// AgenticBAR only reads this value; it never rewrites Touch Bar preferences.
public enum TouchBarPresentationMode: String, Equatable {
    case app
    case appWithControlStrip
    case fullControlStrip
    case functionKeys
    case workflows
    case workflowsWithControlStrip
    case spaces
    case spacesWithControlStrip

    /// A missing or future value is treated as the macOS default mode rather
    /// than as expanded Control Strip, so persistence stays conservative.
    public init(rawPreferenceValue: String?) {
        self = rawPreferenceValue.flatMap(TouchBarPresentationMode.init(rawValue:)) ?? .appWithControlStrip
    }

    public var isExpandedControlStrip: Bool {
        self == .fullControlStrip
    }
}

public enum TouchBarPresentationModeReader {
    private static let presentationModeGlobal = "PresentationModeGlobal" as CFString
    private static let touchBarAgentIdentifier = "com.apple.touchbar.agent" as CFString

    public static var current: TouchBarPresentationMode {
        let value = CFPreferencesCopyAppValue(presentationModeGlobal, touchBarAgentIdentifier) as? String
        return TouchBarPresentationMode(rawPreferenceValue: value)
    }
}
