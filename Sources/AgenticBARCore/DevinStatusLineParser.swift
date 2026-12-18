import Foundation

public struct DevinStatusLine: Equatable {
    public let modelName: String?
    public let permissionMode: String?
    public let contextTokensUsed: Int?
    public let contextTokenLimit: Int?
    public let contextUsagePercent: Int?
    public let runTimerSeconds: TimeInterval?
    public let didReportCompletion: Bool

    public init(modelName: String? = nil,
                permissionMode: String? = nil,
                contextTokensUsed: Int? = nil,
                contextTokenLimit: Int? = nil,
                contextUsagePercent: Int? = nil,
                runTimerSeconds: TimeInterval? = nil,
                didReportCompletion: Bool = false) {
        self.modelName = modelName
        self.permissionMode = permissionMode
        self.contextTokensUsed = contextTokensUsed
        self.contextTokenLimit = contextTokenLimit
        self.contextUsagePercent = contextUsagePercent
        self.runTimerSeconds = runTimerSeconds
        self.didReportCompletion = didReportCompletion
    }
}

/// Parses only facts that are literally present in Devin's TUI tail. Missing
/// values remain nil; AgenticBAR never infers context or timing numbers.
public enum DevinStatusLineParser {
    private static let modes = ["bypass", "normal", "accept-edits", "smart", "plan", "autonomous"]

    public static func parse(visibleBuffer: String) -> DevinStatusLine {
        let tail = String(visibleBuffer.suffix(2_500)).replacingOccurrences(of: "\r", with: "\n")
        let lines = tail.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var model: String?
        var mode: String?
        for line in lines.reversed() {
            guard let parsed = parseModelMode(line: line) else { continue }
            model = parsed.model
            mode = parsed.mode
            break
        }

        var used: Int?
        var limit: Int?
        var percent: Int?
        for line in lines.reversed() {
            guard let parsed = parseContext(line: line) else { continue }
            used = parsed.used
            limit = parsed.limit
            percent = parsed.percent
            break
        }

        return DevinStatusLine(
            modelName: model,
            permissionMode: mode,
            contextTokensUsed: used,
            contextTokenLimit: limit,
            contextUsagePercent: percent,
            runTimerSeconds: parseExplicitTimer(lines: lines),
            didReportCompletion: lines.reversed().prefix(12).contains { line in
                let lower = line.lowercased()
                return lower == "run finished" || lower == "session finished" || lower == "task finished"
                    || lower.hasPrefix("run finished:") || lower.hasPrefix("session finished:")
            }
        )
    }

    private static func parseModelMode(line: String) -> (model: String, mode: String)? {
        // Devin renders model, mode and context on one shared status line:
        //   SWE-2.1 Max · bypass                  Context: 99k / 262k tokens (38%)
        // The mode is therefore the first whitespace-delimited token after
        // the bullet, never the whole remainder of the line.
        let parts = line.split(separator: "·").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 2,
              let remainder = parts.dropFirst().first,
              let mode = remainder.split(separator: " ", omittingEmptySubsequences: true).first?.lowercased(),
              modes.contains(mode),
              !parts[0].isEmpty,
              !parts[0].contains("Context:") else { return nil }
        return (parts[0], mode)
    }

    private static func parseContext(line: String) -> (used: Int, limit: Int, percent: Int)? {
        guard let range = line.range(of: "Context:", options: .caseInsensitive) else { return nil }
        let pattern = #"([0-9][0-9,.]*)\s*([kKmM]?)\s*/\s*([0-9][0-9,.]*)\s*([kKmM]?)\s*tokens?\s*\((\d{1,3})%\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(range.upperBound..<line.endIndex, in: line)) else { return nil }
        func group(_ index: Int) -> String? {
            guard match.range(at: index).location != NSNotFound,
                  let r = Range(match.range(at: index), in: line) else { return nil }
            return String(line[r])
        }
        guard let usedText = group(1), let usedUnit = group(2),
              let limitText = group(3), let limitUnit = group(4),
              let percentText = group(5),
              let used = scaledNumber(usedText, unit: usedUnit),
              let limit = scaledNumber(limitText, unit: limitUnit),
              let percent = Int(percentText) else { return nil }
        return (used, limit, percent)
    }

    private static func scaledNumber(_ text: String, unit: String) -> Int? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: "")) else { return nil }
        let multiplier: Double
        switch unit.lowercased() {
        case "k": multiplier = 1_000
        case "m": multiplier = 1_000_000
        default: multiplier = 1
        }
        return Int((value * multiplier).rounded())
    }

    /// Devin's spinner line carries the current turn's own timer:
    ///   ⠸ Running tools · 22m 51s (esc twice to interrupt)
    /// Durations elsewhere in the transcript are prose and must never be
    /// mistaken for the run timer, so only the interrupt-hint line qualifies.
    private static func parseExplicitTimer(lines: [String]) -> TimeInterval? {
        for line in lines.reversed() {
            guard line.contains("esc twice to interrupt") || line.contains("esc again to interrupt"),
                  let bulletRange = line.range(of: "·") else { continue }
            var remainder = String(line[bulletRange.upperBound...])
            if let paren = remainder.firstIndex(of: "(") {
                remainder = String(remainder[..<paren])
            }
            if let seconds = parseDurationTokens(remainder), seconds > 0 {
                return seconds
            }
        }
        return nil
    }

    /// Parses Devin's compact duration tokens: `1h 2m 3s`, `22m 51s`, `51s`.
    private static func parseDurationTokens(_ text: String) -> TimeInterval? {
        let pattern = #"^(?:\s*(\d+)h)?(?:\s*(\d+)m)?(?:\s*(\d+)s)?\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)),
              match.range(at: 0).length == text.count,
              !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        func number(_ index: Int) -> Int? {
            guard match.range(at: index).location != NSNotFound,
                  let r = Range(match.range(at: index), in: text) else { return nil }
            return Int(text[r])
        }
        let hours = number(1) ?? 0
        let minutes = number(2) ?? 0
        let seconds = number(3) ?? 0
        guard number(1) != nil || number(2) != nil || number(3) != nil else { return nil }
        return TimeInterval(hours * 3600 + minutes * 60 + seconds)
    }
}
