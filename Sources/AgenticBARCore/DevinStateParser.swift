import Foundation

/// Classifies the visible Terminal buffer. Only the tail is relevant because
/// Devin's transient prompt and spinner live at the bottom of the screen.
public enum DevinStateParser {
    private static let inspectedCharacterCount = 1_800

    public static func parse(visibleBuffer: String) -> SessionState {
        let tail = normalizedTail(visibleBuffer)

        if isApprovalPrompt(tail) {
            return .waitingApproval
        }
        if tail.contains("esc twice to interrupt") || tail.contains("esc again to interrupt") {
            return .working
        }
        if isErrorTail(tail) {
            return .error
        }
        return .idle
    }

    /// Extracts the most recent human-readable action or step from the CLI
    /// tail. Decorative input-box and model/status lines are ignored.
    public static func lastActivity(visibleBuffer: String) -> String? {
        let lines = normalizedTail(visibleBuffer)
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        for line in lines.reversed() {
            guard isActivityLine(line) else { continue }
            return String(line.prefix(90))
        }
        return nil
    }

    private static func normalizedTail(_ visibleBuffer: String) -> String {
        String(visibleBuffer.suffix(inspectedCharacterCount))
            .replacingOccurrences(of: "\r", with: "\n")
    }

    private static func isErrorTail(_ text: String) -> Bool {
        text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .suffix(8)
            .contains { line in
                line.hasPrefix("error:") || line.hasPrefix("✗") || line.hasPrefix("x ") || line.hasPrefix("failed:")
            }
    }

    private static func isActivityLine(_ line: String) -> Bool {
        guard !line.isEmpty else { return false }
        if line.contains("↑↓ select") || line.contains("esc cancel") { return false }
        if line.hasPrefix("❭") || line.hasPrefix("─") { return false }
        if line.contains("Context:") && line.contains("SWE-") { return false }
        if line == "Allow" || line == "Bypass mode" || line == "Deny" { return false }
        return line.hasPrefix("✓") || line.hasPrefix("⏺") || line.hasPrefix("✗")
            || line.contains("Running tools") || line.contains("Thinking")
            || line.lowercased().hasPrefix("error:")
    }

    private static func isApprovalPrompt(_ text: String) -> Bool {
        guard text.contains("↑↓ select"),
              text.contains("1-4 scope"),
              text.contains("esc cancel") else {
            return false
        }

        // Require the approval card's line structure as well as its footer.
        // This prevents prose that happens to mention Allow, Deny, or Bypass
        // mode from being mistaken for an open prompt.
        let lines = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { rawLine -> String in
                var line = rawLine.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("❭ ") {
                    line = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                }
                return line
            }
        guard let allowIndex = lines.lastIndex(where: { line in
            line == "Allow" || line.hasPrefix("Allow ")
        }) else {
            return false
        }

        let followingLines = lines.dropFirst(allowIndex + 1).prefix(3)
        return followingLines.contains { $0.hasPrefix("Bypass mode") }
            && followingLines.contains { $0 == "Deny" || $0.hasPrefix("Deny ") }
    }
}
