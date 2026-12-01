import Foundation

public struct AgenticBarConfig: Codable, Equatable {
    public var rightSideControls: [SystemControl]
    public var pollIntervalSeconds: TimeInterval

    public static let `default` = AgenticBarConfig(
        rightSideControls: SystemControl.allCases,
        pollIntervalSeconds: 1.0
    )

    public init(rightSideControls: [SystemControl], pollIntervalSeconds: TimeInterval) {
        self.rightSideControls = rightSideControls
        self.pollIntervalSeconds = pollIntervalSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case rightSideControls
        case pollIntervalSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawControls = try container.decodeIfPresent([String].self, forKey: .rightSideControls)
            ?? SystemControl.allCases.map(\.rawValue)
        rightSideControls = rawControls.compactMap(SystemControl.init(rawValue:))
        pollIntervalSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .pollIntervalSeconds) ?? 1.0
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rightSideControls.map(\.rawValue), forKey: .rightSideControls)
        try container.encode(pollIntervalSeconds, forKey: .pollIntervalSeconds)
    }

    /// The control order is fixed so the muscle memory matches the standard
    /// Control Strip; configuration only chooses which of them are pinned.
    /// Polling is clamped to at most once per second.
    public func normalized() -> AgenticBarConfig {
        let requested = Set(rightSideControls)
        let controls = SystemControl.allCases.filter { requested.contains($0) }
        return AgenticBarConfig(
            rightSideControls: controls,
            pollIntervalSeconds: max(1.0, pollIntervalSeconds)
        )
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
