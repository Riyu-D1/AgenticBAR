import Foundation

/// Pure session list and focus behavior, kept independent from AppKit so it
/// can be tested without Touch Bar hardware.
public struct SessionTracker {
    public private(set) var sessions: [AgentSession] = []
    public private(set) var focusedSessionID: String?

    public init() {}

    public mutating func update(_ newSessions: [AgentSession]) {
        sessions = newSessions.sorted { lhs, rhs in
            if lhs.windowID == rhs.windowID { return lhs.id < rhs.id }
            return lhs.windowID < rhs.windowID
        }

        if let focusedSessionID, sessions.contains(where: { $0.id == focusedSessionID }) {
            return
        }
        focusedSessionID = preferredFocus?.id
    }

    public mutating func tap(sessionID: String) {
        guard sessions.contains(where: { $0.id == sessionID }) else { return }
        if focusedSessionID == sessionID {
            focusNextSession()
        } else {
            focusedSessionID = sessionID
        }
    }

    public mutating func focusNextSession() {
        guard !sessions.isEmpty else {
            focusedSessionID = nil
            return
        }
        guard let focusedSessionID,
              let index = sessions.firstIndex(where: { $0.id == focusedSessionID }) else {
            self.focusedSessionID = sessions[0].id
            return
        }
        self.focusedSessionID = sessions[(index + 1) % sessions.count].id
    }

    public var focusedSession: AgentSession? {
        guard let focusedSessionID else { return nil }
        return sessions.first { $0.id == focusedSessionID }
    }

    /// Approval buttons target the focused prompt when possible. If the user
    /// is focused on another session, the first waiting session is still
    /// answerable rather than hiding the controls altogether.
    public var approvalSession: AgentSession? {
        if focusedSession?.state == .waitingApproval {
            return focusedSession
        }
        return sessions.first { $0.state == .waitingApproval }
    }

    public func session(id: String) -> AgentSession? {
        sessions.first { $0.id == id }
    }

    private var preferredFocus: AgentSession? {
        sessions.first { $0.state == .waitingApproval } ?? sessions.first
    }
}
