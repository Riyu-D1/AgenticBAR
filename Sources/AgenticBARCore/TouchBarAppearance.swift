import Foundation

public enum TrayTintStyle: Equatable {
    case inactive
    case active
    case attention
}

public struct TrayButtonAppearance: Equatable {
    public var tintStyle: TrayTintStyle
    public var opacity: Double
    public var badgeCount: Int?
    public var pulse: Bool
    public var accessibilityLabel: String

    public init(tintStyle: TrayTintStyle,
                opacity: Double,
                badgeCount: Int?,
                pulse: Bool,
                accessibilityLabel: String) {
        self.tintStyle = tintStyle
        self.opacity = opacity
        self.badgeCount = badgeCount
        self.pulse = pulse
        self.accessibilityLabel = accessibilityLabel
    }
}

/// Pure state-to-appearance mapping. AppKit views consume these values so the
/// native look and Reduce Motion behavior are testable without Touch Bar hardware.
public enum TouchBarAppearancePlanner {
    public static func trayAppearance(sessions: [AgentSession], reduceMotion: Bool) -> TrayButtonAppearance {
        let badgeCount = sessions.count > 1 ? sessions.count : nil

        if sessions.contains(where: { $0.state == .waitingApproval }) {
            return TrayButtonAppearance(
                tintStyle: .attention,
                opacity: 1,
                badgeCount: badgeCount,
                pulse: !reduceMotion,
                accessibilityLabel: accessibilityLabel(prefix: "Devin needs approval", sessions: sessions)
            )
        }

        if sessions.contains(where: { $0.state == .working }) {
            return TrayButtonAppearance(
                tintStyle: .active,
                opacity: reduceMotion ? 1 : 0.9,
                badgeCount: badgeCount,
                pulse: !reduceMotion,
                accessibilityLabel: accessibilityLabel(prefix: "Devin is working", sessions: sessions)
            )
        }

        return TrayButtonAppearance(
            tintStyle: .inactive,
            opacity: 0.52,
            badgeCount: badgeCount,
            pulse: false,
            accessibilityLabel: accessibilityLabel(prefix: sessions.isEmpty ? "No Devin sessions" : "Devin is idle", sessions: sessions)
        )
    }

    public static func segmentTitle(for session: AgentSession) -> String {
        let task = DevinWindowTitleParser.shortenedTaskName(session.taskName, maximumCharacters: 16)
        return "\(task) · \(compactStateName(for: session.state)) · \(compactElapsed(session.elapsedSeconds))"
    }

    public static func statsText(sessions: [AgentSession], selectedSession: AgentSession?) -> String {
        let summary = SessionStatsPlanner.summary(
            sessions: sessions,
            completions: [],
            selectedSession: selectedSession,
            now: Date()
        )
        return statsText(summary: summary)
    }

    public static func statsText(summary: SessionStatsSummary, compact: Bool = false) -> String {
        if compact {
            // The detail page already shows model, mode and context in its
            // subtitle. The compact cluster keeps counts and truthful working
            // time so the item always fits beside the detail controls.
            return [
                "\(summary.running) running",
                "\(summary.waiting) waiting",
                "\(summary.doneToday) done today",
                "\(compactElapsed(summary.totalActiveSeconds)) working"
            ].joined(separator: " · ")
        }
        var parts = [
            "\(summary.running) running",
            "\(summary.waiting) waiting",
            "\(summary.doneToday) done today",
            "\(compactElapsed(summary.totalActiveSeconds)) working"
        ]
        if let modelName = summary.modelName, !modelName.isEmpty {
            parts.append(modelName)
        }
        if let mode = summary.permissionMode, !mode.isEmpty {
            parts.append(mode)
        }
        if let used = summary.contextTokensUsed,
           let limit = summary.contextTokenLimit,
           let percent = summary.contextUsagePercent {
            parts.append("ctx \(compactTokenCount(used))/\(compactTokenCount(limit)) \(percent)%")
        }
        return parts.joined(separator: " · ")
    }

    public static func pillTitle(for session: AgentSession, elapsedSeconds: TimeInterval?) -> String {
        let task = DevinWindowTitleParser.shortenedTaskName(session.taskName, maximumCharacters: 28)
        return "\(task) · \(compactElapsed(elapsedSeconds ?? session.elapsedSeconds))"
    }

    public static func detailSubtitle(for session: AgentSession, elapsedSeconds: TimeInterval?) -> String {
        var parts = [
            longStateName(for: session.state),
            compactElapsed(elapsedSeconds ?? session.elapsedSeconds)
        ]
        if let activity = session.lastActivity, !activity.isEmpty {
            parts.append(activity)
        } else {
            parts.append("No recent step reported")
        }
        if let modelName = session.modelName, !modelName.isEmpty {
            parts.append(modelName)
        }
        if let mode = session.permissionMode, !mode.isEmpty {
            parts.append(mode)
        }
        if let used = session.contextTokensUsed,
           let limit = session.contextTokenLimit,
           let percent = session.contextUsagePercent {
            parts.append("ctx \(compactTokenCount(used))/\(compactTokenCount(limit)) \(percent)%")
        }
        return parts.joined(separator: " · ")
    }

    public static func compactTokenCount(_ tokens: Int) -> String {
        if tokens >= 1_000_000 {
            return String(format: "%.1fM", Double(tokens) / 1_000_000)
        }
        if tokens >= 1_000 {
            return "\(tokens / 1_000)k"
        }
        return "\(tokens)"
    }

    public static func longStateName(for state: SessionState) -> String {
        switch state {
        case .working: return "Working"
        case .waitingApproval: return "Waiting for approval"
        case .done: return "Done"
        case .idle: return "Idle"
        case .error: return "Error"
        }
    }

    public static func compactElapsed(_ elapsedSeconds: TimeInterval?) -> String {
        guard let elapsedSeconds else { return "—" }
        let totalSeconds = max(0, Int(elapsedSeconds.rounded(.down)))
        if totalSeconds < 60 { return "<1m" }
        let minutes = totalSeconds / 60
        if minutes < 60 { return "\(minutes)m" }
        return String(format: "%dh%02dm", minutes / 60, minutes % 60)
    }

    private static func compactStateName(for state: SessionState) -> String {
        switch state {
        case .working: return "working"
        case .waitingApproval: return "waiting"
        case .done: return "done"
        case .idle: return "idle"
        case .error: return "error"
        }
    }

    private static func accessibilityLabel(prefix: String, sessions: [AgentSession]) -> String {
        guard !sessions.isEmpty else { return prefix }
        return "\(prefix), \(sessions.count) session\(sessions.count == 1 ? "" : "s")"
    }
}
