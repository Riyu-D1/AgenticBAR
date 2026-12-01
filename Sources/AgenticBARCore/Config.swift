import Foundation

public struct AgenticBarConfig: Codable, Equatable {
    public var pollIntervalSeconds: TimeInterval

    public static let `default` = AgenticBarConfig(pollIntervalSeconds: 1.0)

    public init(pollIntervalSeconds: TimeInterval) {
        self.pollIntervalSeconds = pollIntervalSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case pollIntervalSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pollIntervalSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .pollIntervalSeconds) ?? 1.0
    }

    /// v2 never replaces or reorders the real Control Strip. Older v1 config
    /// files may still contain `rightSideControls`; it is intentionally ignored.
    public func normalized() -> AgenticBarConfig {
        AgenticBarConfig(pollIntervalSeconds: max(1.0, pollIntervalSeconds))
    }
}

public final class ConfigStore {
    public static var defaultFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".agenticbar", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    public let fileURL: URL

    public init(fileURL: URL = ConfigStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    public func load() -> AgenticBarConfig {
        let fileManager = FileManager.default
        let directory = fileURL.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        if !fileManager.fileExists(atPath: fileURL.path) {
            write(.default)
        }

        guard let data = try? Data(contentsOf: fileURL),
              let config = try? JSONDecoder().decode(AgenticBarConfig.self, from: data) else {
            return .default.normalized()
        }
        return config.normalized()
    }

    private func write(_ config: AgenticBarConfig) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config.normalized()) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
