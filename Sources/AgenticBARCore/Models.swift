import Foundation

public enum SessionState: String, Codable, Equatable {
    case working
    case waitingApproval
    case done
    case idle
}

public enum ApprovalAction: Equatable {
    case allowOnce
    case alwaysAllow
    case reject
}

public enum SystemControl: String, Codable, CaseIterable, Equatable {
    case brightnessDown
    case brightnessUp
    case volumeDown
    case volumeUp
    case mute
}

public struct AgentSession: Equatable {
    public let id: String
    public let sourceName: String
    public let taskName: String
    public let state: SessionState
    public let windowID: Int
    public let tty: String?

    public init(id: String,
                sourceName: String,
                taskName: String,
                state: SessionState,
                windowID: Int,
                tty: String?) {
        self.id = id
        self.sourceName = sourceName
        self.taskName = taskName
        self.state = state
        self.windowID = windowID
        self.tty = tty
    }
}
