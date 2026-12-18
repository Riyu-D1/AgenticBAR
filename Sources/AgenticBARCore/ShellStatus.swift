import Foundation

public enum TouchBarAvailability: Equatable, CustomStringConvertible {
    case available
    case noHardware
    case unsupportedSystem

    public var canPresent: Bool { self == .available }

    public var description: String {
        switch self {
        case .available: return "available"
        case .noHardware: return "no-hardware"
        case .unsupportedSystem: return "unsupported-system"
        }
    }

    /// Hardware wins over the private API check. A Mac without a Touch Bar
    /// should explain that plainly, even if the system frameworks are present.
    public static func resolve(hardwarePresent: Bool, systemSupported: Bool) -> TouchBarAvailability {
        if !hardwarePresent { return .noHardware }
        if !systemSupported { return .unsupportedSystem }
        return .available
    }
}

public struct ShellSnapshot: Equatable {
    public var isPaused: Bool
    public var accessibilityTrusted: Bool
    public var permissionMessage: String?
    public var sessionCount: Int
    public var devinCLIInstalled: Bool
    public var devinProcessSeen: Bool
    public var touchBar: TouchBarAvailability

    public init(isPaused: Bool,
                accessibilityTrusted: Bool,
                permissionMessage: String?,
                sessionCount: Int,
                devinCLIInstalled: Bool,
                devinProcessSeen: Bool,
                touchBar: TouchBarAvailability) {
        self.isPaused = isPaused
        self.accessibilityTrusted = accessibilityTrusted
        self.permissionMessage = permissionMessage
        self.sessionCount = sessionCount
        self.devinCLIInstalled = devinCLIInstalled
        self.devinProcessSeen = devinProcessSeen
        self.touchBar = touchBar
    }
}

/// Menu-bar copy for people with Devin, without Devin, and without a Touch Bar.
public enum ShellCopy {
    public static func statusTitle(for snapshot: ShellSnapshot) -> String {
        if snapshot.isPaused { return "AgenticBAR is paused" }
        if let permissionMessage = snapshot.permissionMessage { return permissionMessage }
        if snapshot.sessionCount == 1 { return "1 Devin session" }
        if snapshot.sessionCount > 1 { return "\(snapshot.sessionCount) Devin sessions" }
        if snapshot.devinProcessSeen { return "Devin is running, no session visible yet" }
        if !snapshot.devinCLIInstalled { return "Devin CLI is not installed" }
        return "Waiting for a Devin session"
    }

    public static func touchBarDetail(for snapshot: ShellSnapshot) -> String? {
        switch snapshot.touchBar {
        case .available:
            return nil
        case .noHardware:
            return "This Mac has no Touch Bar. Sessions stay in the menu."
        case .unsupportedSystem:
            return "Touch Bar control is unavailable on this macOS."
        }
    }

    public static func openTouchBarEnabled(for snapshot: ShellSnapshot) -> Bool {
        !snapshot.isPaused && snapshot.touchBar.canPresent
    }

    public static func showsAccessibilityAction(for snapshot: ShellSnapshot) -> Bool {
        !snapshot.isPaused && !snapshot.accessibilityTrusted
    }
}
