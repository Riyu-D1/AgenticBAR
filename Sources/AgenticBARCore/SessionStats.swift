import Foundation

public struct SessionCompletion: Codable, Equatable {
    public let sessionID: String
    public let finishedAt: Date

    public init(sessionID: String, finishedAt: Date) {
        self.sessionID = sessionID
        self.finishedAt = finishedAt
    }
}

public struct SessionStatsSummary: Equatable {
    public let running: Int
    public let waiting: Int
    public let doneToday: Int
    public let totalActiveSeconds: TimeInterval
    public let modelName: String?

    public init(running: Int,
                waiting: Int,
                doneToday: Int,
                totalActiveSeconds: TimeInterval,
                modelName: String?) {
        self.running = running
        self.waiting = waiting
        self.doneToday = doneToday
        self.totalActiveSeconds = totalActiveSeconds
        self.modelName = modelName
    }
}

public enum SessionStatsPlanner {
    public static func summary(sessions: [AgentSession],
                               completions: [SessionCompletion],
                               selectedSession: AgentSession?,
                               now: Date,
                               calendar: Calendar = .current) -> SessionStatsSummary {
        let startOfToday = calendar.startOfDay(for: now)
        let completionCount = completions.filter { calendar.isDate($0.finishedAt, inSameDayAs: now) || $0.finishedAt >= startOfToday }.count
        let visibleDoneCount = sessions.filter { $0.state == .done }.count
        let activeSeconds = sessions.reduce(0.0) { partial, session in
            partial + max(0, session.elapsedSeconds ?? 0)
        }
        return SessionStatsSummary(
            running: sessions.filter { $0.state == .working }.count,
            waiting: sessions.filter { $0.state == .waitingApproval }.count,
            doneToday: max(completionCount, visibleDoneCount),
            totalActiveSeconds: activeSeconds,
            modelName: selectedSession?.modelName ?? sessions.compactMap(\.modelName).first
        )
    }
}
