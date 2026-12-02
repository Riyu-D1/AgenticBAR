import Foundation

/// Persists only completion timestamps and opaque session identifiers so the
/// "done today" count survives an app relaunch without storing task names or
/// Terminal contents.
public final class CompletionStatsStore {
    public static var defaultFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".agenticbar", isDirectory: true)
            .appendingPathComponent("completions.json")
    }

    public let fileURL: URL

    public init(fileURL: URL = CompletionStatsStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    public func load(now: Date = Date(), calendar: Calendar = .current) -> [SessionCompletion] {
        guard let data = try? Data(contentsOf: fileURL),
              let events = try? JSONDecoder().decode([SessionCompletion].self, from: data) else {
            return []
        }
        let startOfToday = calendar.startOfDay(for: now)
        return events.filter { $0.finishedAt >= startOfToday }
    }

    public func save(_ events: [SessionCompletion], now: Date = Date(), calendar: Calendar = .current) {
        let startOfToday = calendar.startOfDay(for: now)
        let today = events.filter { $0.finishedAt >= startOfToday }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(today)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("AgenticBAR: could not persist completion statistics")
        }
    }
}
