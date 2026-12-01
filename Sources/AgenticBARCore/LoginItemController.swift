import Foundation
import ServiceManagement

public enum LoginItemError: Error, Equatable, CustomStringConvertible {
    case requiresApplicationBundle

    public var description: String {
        switch self {
        case .requiresApplicationBundle:
            return "launch at login is available in the installed AgenticBAR app"
        }
    }
}

public enum LoginItemController {
    /// SMAppService needs a real .app bundle. The development executable can
    /// still be launched directly by SwiftPM, where Bundle.main is not one.
    public static var isSupported: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    public static var isEnabled: Bool {
        guard isSupported else { return false }
        let status = SMAppService.mainApp.status
        return status == .enabled || status == .requiresApproval
    }

    public static func setEnabled(_ enabled: Bool) throws {
        guard isSupported else { throw LoginItemError.requiresApplicationBundle }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
