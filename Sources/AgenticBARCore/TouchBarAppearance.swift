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

public struct TrayMotion: Equatable {
    public var pulses: Bool
    public var duration: TimeInterval
    public var minimumOpacity: Double
    public var maximumOpacity: Double

    public init(pulses: Bool, duration: TimeInterval, minimumOpacity: Double, maximumOpacity: Double) {
        self.pulses = pulses
        self.duration = duration
        self.minimumOpacity = minimumOpacity
        self.maximumOpacity = maximumOpacity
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

    /// Working breathes slowly. Approval is a little faster, and neither dips
    /// far enough to look like the control is flickering or disabled.
    public static func trayMotion(for appearance: TrayButtonAppearance) -> TrayMotion {
        guard appearance.pulse else {
            return TrayMotion(
                pulses: false,
                duration: 0,
                minimumOpacity: appearance.opacity,
                maximumOpacity: appearance.opacity
            )
        }
        switch appearance.tintStyle {
        case .attention:
            return TrayMotion(pulses: true, duration: 1.35, minimumOpacity: 0.78, maximumOpacity: 1)
        case .active, .inactive:
            return TrayMotion(pulses: true, duration: 3.2, minimumOpacity: 0.72, maximumOpacity: 1)
        }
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
            // Touch Bar space is scarce. The compact cluster keeps the facts
            // that must always be visible; model, mode and context remain in
            // the detail subtitle and the menu-bar menu.
            return [
                "\(summary.running) running",
                "\(summary.waiting) waiting",
                "\(summary.doneToday) done",
                "\(compactElapsed(summary.totalActiveSeconds))"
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

    private static func accessibilityLabel(prefix: String, sessions: [AgentSession]) -> String {
        guard !sessions.isEmpty else { return prefix }
        return "\(prefix), \(sessions.count) session\(sessions.count == 1 ? "" : "s")"
    }
}
