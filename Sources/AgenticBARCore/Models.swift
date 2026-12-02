import Foundation

public enum SessionState: String, Codable, Equatable {
    case working
    case waitingApproval
    case done
    case idle
    case error
}

public enum ApprovalAction: Equatable {
    case allowOnce
    case alwaysAllow
    case reject
}

public enum SessionTiming {
    /// How long a working-to-idle transition is surfaced as a transient done state.
    public static let doneStateDuration: TimeInterval = 2.0
    /// How long the expanded system-modal bar remains open without user interaction.
    public static let expandedAutoCloseDelay: TimeInterval = 8.0
}

public enum SessionTimeSource: String, Codable, Equatable {
    case tuiTimer = "tui-timer"
    case workingClock = "working-clock"
    case etimeFallback = "etime-fallback"
}

public struct AgentSession: Equatable {
    public let id: String
    public let sourceName: String
    public let taskName: String
    public let state: SessionState
    public let windowID: Int
    public let tty: String?
    /// Truthful active working/waiting time. Despite the historical property
    /// name, this is no longer ps(1) etime or process wall-clock age.
    public let elapsedSeconds: TimeInterval?
    public let timeSource: SessionTimeSource
    public let processKey: String?
    public let tuiTimerSeconds: TimeInterval?
    public let modelName: String?
    public let permissionMode: String?
    public let contextTokensUsed: Int?
    public let contextTokenLimit: Int?
    public let contextUsagePercent: Int?
    public let didReportCompletion: Bool
    public let lastActivity: String?

    public init(id: String,
                sourceName: String,
                taskName: String,
                state: SessionState,
                windowID: Int,
                tty: String?,
                elapsedSeconds: TimeInterval? = nil,
                timeSource: SessionTimeSource = .workingClock,
                processKey: String? = nil,
                tuiTimerSeconds: TimeInterval? = nil,
                modelName: String? = nil,
                permissionMode: String? = nil,
                contextTokensUsed: Int? = nil,
                contextTokenLimit: Int? = nil,
                contextUsagePercent: Int? = nil,
                didReportCompletion: Bool = false,
                lastActivity: String? = nil) {
        self.id = id
        self.sourceName = sourceName
        self.taskName = taskName
        self.state = state
        self.windowID = windowID
        self.tty = tty
        self.elapsedSeconds = elapsedSeconds
        self.timeSource = timeSource
        self.processKey = processKey
        self.tuiTimerSeconds = tuiTimerSeconds
        self.modelName = modelName
        self.permissionMode = permissionMode
        self.contextTokensUsed = contextTokensUsed
        self.contextTokenLimit = contextTokenLimit
        self.contextUsagePercent = contextUsagePercent
        self.didReportCompletion = didReportCompletion
        self.lastActivity = lastActivity
    }
}
