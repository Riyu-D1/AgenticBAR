import Foundation

public enum DevinWindowTitleParser {
    /// Terminal's title is shaped like:
    /// `user — devin: Task name — node ◂ command — 80×24`.
    /// The task itself is what sits between `devin:` and Terminal's next
    /// em-dash separator.
    public static func taskName(fromWindowTitle title: String) -> String? {
        let marker = "devin:"
        guard let markerRange = title.range(of: marker) else { return nil }

        var remainder = String(title[markerRange.upperBound...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // In `devin: — node …` there is no task between the marker and
        // Terminal's metadata separator. Because trimming removes the space
        // before that leading em dash, recognize it before looking for the
        // normal interior separator.
        if remainder.hasPrefix("—") { return nil }
        if let separator = remainder.range(of: " — ") {
            remainder = String(remainder[..<separator.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return remainder.isEmpty ? nil : remainder
    }

    public static func shortenedTaskName(_ taskName: String, maximumCharacters: Int = 24) -> String {
        guard taskName.count > maximumCharacters else { return taskName }
        let endIndex = taskName.index(taskName.startIndex, offsetBy: maximumCharacters - 1)
        return String(taskName[..<endIndex]).trimmingCharacters(in: .whitespaces) + "…"
    }
}
