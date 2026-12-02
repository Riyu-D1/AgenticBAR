import Foundation

/// Pure session list and focus behavior, kept independent from AppKit so it
/// can be tested without Touch Bar hardware.
public struct SessionTracker {
    public private(set) var sessions: [AgentSession] = []
    public private(set) var focusedSessionID: String?
    public private(set) var completionEvents: [SessionCompletion] = []
    public private(set) var completionEventCount = 0

    public init(completionEvents: [SessionCompletion] = []) {
        self.completionEvents = completionEvents
        self.completionEventCount = completionEvents.count
    }

    public mutating func update(_ newSessions: [AgentSession]) {
        update(newSessions, now: Date())
    }

    public mutating func update(_ newSessions: [AgentSession], now: Date) {
        let previousStates = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0.state) })
        var sortedSessions = newSessions.sorted { lhs, rhs in
            if lhs.windowID == rhs.windowID { return lhs.id < rhs.id }
            return lhs.windowID < rhs.windowID
        }

        // Returning to the prompt in a live process is not a completion.
        // Completions are recorded only by SessionRuntimeTracker when a
        // process that worked exits, or the TUI itself reports a finished run.
        _ = previousStates
        let startOfToday = Calendar.current.startOfDay(for: now)
        completionEvents = completionEvents.filter { $0.finishedAt >= startOfToday }
        sessions = sortedSessions

        if let focusedSessionID, sessions.contains(where: { $0.id == focusedSessionID }) {
            return
        }
        focusedSessionID = preferredFocus?.id
    }

    /// Records a completion once per opaque process key. The same pid can
    /// never be counted twice in a day, no matter how often it goes idle.
    public mutating func recordCompletion(_ completion: SessionCompletion) {
        guard !completionEvents.contains(where: { $0.sessionID == completion.sessionID }) else { return }
        completionEvents.append(completion)
        completionEventCount += 1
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

private extension AgentSession {
    func replacingState(_ state: SessionState) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: sourceName,
            taskName: taskName,
            state: state,
            windowID: windowID,
            tty: tty,
            elapsedSeconds: elapsedSeconds,
            modelName: modelName,
            lastActivity: lastActivity
        )
    }
}
