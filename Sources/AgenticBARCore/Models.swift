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

public struct AgentSession: Equatable {
    public let id: String
    public let sourceName: String
    public let taskName: String
    public let state: SessionState
    public let windowID: Int
    public let tty: String?
    public let elapsedSeconds: TimeInterval?
    public let modelName: String?
    public let lastActivity: String?

    public init(id: String,
                sourceName: String,
                taskName: String,
                state: SessionState,
                windowID: Int,
                tty: String?,
                elapsedSeconds: TimeInterval? = nil,
                modelName: String? = nil,
                lastActivity: String? = nil) {
        self.id = id
        self.sourceName = sourceName
        self.taskName = taskName
        self.state = state
        self.windowID = windowID
        self.tty = tty
        self.elapsedSeconds = elapsedSeconds
        self.modelName = modelName
        self.lastActivity = lastActivity
    }
}
