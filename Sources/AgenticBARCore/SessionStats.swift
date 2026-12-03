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
    public let permissionMode: String?
    public let contextTokensUsed: Int?
    public let contextTokenLimit: Int?
    public let contextUsagePercent: Int?

    public init(running: Int,
                waiting: Int,
                doneToday: Int,
                totalActiveSeconds: TimeInterval,
                modelName: String?,
                permissionMode: String? = nil,
                contextTokensUsed: Int? = nil,
                contextTokenLimit: Int? = nil,
                contextUsagePercent: Int? = nil) {
        self.running = running
        self.waiting = waiting
        self.doneToday = doneToday
        self.totalActiveSeconds = totalActiveSeconds
        self.modelName = modelName
        self.permissionMode = permissionMode
        self.contextTokensUsed = contextTokensUsed
        self.contextTokenLimit = contextTokenLimit
        self.contextUsagePercent = contextUsagePercent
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
        let activeSeconds = sessions.reduce(0.0) { partial, session in
            partial + max(0, session.elapsedSeconds ?? 0)
        }
        return SessionStatsSummary(
            running: sessions.filter { $0.state == .working }.count,
            waiting: sessions.filter { $0.state == .waitingApproval }.count,
            doneToday: completionCount,
            totalActiveSeconds: activeSeconds,
            modelName: selectedSession?.modelName ?? sessions.compactMap(\.modelName).first,
            permissionMode: selectedSession?.permissionMode ?? sessions.compactMap(\.permissionMode).first,
            contextTokensUsed: selectedSession?.contextTokensUsed ?? sessions.compactMap(\.contextTokensUsed).first,
            contextTokenLimit: selectedSession?.contextTokenLimit ?? sessions.compactMap(\.contextTokenLimit).first,
            contextUsagePercent: selectedSession?.contextUsagePercent ?? sessions.compactMap(\.contextUsagePercent).first
        )
    }
}
