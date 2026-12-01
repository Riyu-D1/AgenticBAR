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
                pulse: false,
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
        guard !sessions.isEmpty else { return "No running Devin sessions" }

        let running = sessions.filter { $0.state == .working }.count
        let waiting = sessions.filter { $0.state == .waitingApproval }.count
        let done = sessions.filter { $0.state == .done }.count
        var parts: [String] = [
            "\(running) running",
            "\(waiting) waiting",
            "\(done) done"
        ]
        if running == 0 && waiting == 0 && done == 0 {
            parts.append(sessions.count == 1 ? "1 idle" : "\(sessions.count) idle")
        }

        if let model = selectedSession?.modelName ?? sessions.compactMap(\.modelName).first {
            parts.append(model)
        }
        return parts.joined(separator: " · ")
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
        }
    }

    private static func accessibilityLabel(prefix: String, sessions: [AgentSession]) -> String {
        guard !sessions.isEmpty else { return prefix }
        return "\(prefix), \(sessions.count) session\(sessions.count == 1 ? "" : "s")"
    }
}
