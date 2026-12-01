import Foundation

/// Classifies the visible Terminal buffer. Only the tail is relevant because
/// Devin's transient prompt and spinner live at the bottom of the screen.
public enum DevinStateParser {
    private static let inspectedCharacterCount = 1_800

    public static func parse(visibleBuffer: String) -> SessionState {
        let tail = String(visibleBuffer.suffix(inspectedCharacterCount))
            .replacingOccurrences(of: "\r", with: "\n")

        if isApprovalPrompt(tail) {
            return .waitingApproval
        }
        if tail.contains("esc twice to interrupt") || tail.contains("esc again to interrupt") {
            return .working
        }
        return .idle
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
