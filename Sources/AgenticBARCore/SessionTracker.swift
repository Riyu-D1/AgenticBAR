import Foundation

/// Pure session list and focus behavior, kept independent from AppKit so it
/// can be tested without Touch Bar hardware.
public struct SessionTracker {
    public private(set) var sessions: [AgentSession] = []
    public private(set) var focusedSessionID: String?
    public private(set) var completionEvents: [SessionCompletion] = []
    public private(set) var completionEventCount = 0
    private var completionStartedAt: [String: Date] = [:]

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

        // Devin's terminal buffer does not expose a separate persistent done
        // state. Preserve a brief completion state when a session transitions
        // from working back to its idle prompt, then let it settle to idle.
        for index in sortedSessions.indices {
            let session = sortedSessions[index]
            switch session.state {
            case .idle:
                if previousStates[session.id] == .working {
                    completionStartedAt[session.id] = now
                    completionEvents.append(SessionCompletion(sessionID: session.id, finishedAt: now))
                    completionEventCount += 1
                }
                if let started = completionStartedAt[session.id],
                   now.timeIntervalSince(started) <= SessionTiming.doneStateDuration {
                    sortedSessions[index] = session.replacingState(.done)
                } else {
                    completionStartedAt.removeValue(forKey: session.id)
                }
            case .done, .working, .waitingApproval, .error:
                completionStartedAt.removeValue(forKey: session.id)
            }
        }

        let liveIDs = Set(sortedSessions.map(\.id))
        completionStartedAt = completionStartedAt.filter { liveIDs.contains($0.key) }
        let startOfToday = Calendar.current.startOfDay(for: now)
        completionEvents = completionEvents.filter { $0.finishedAt >= startOfToday }
        sessions = sortedSessions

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
