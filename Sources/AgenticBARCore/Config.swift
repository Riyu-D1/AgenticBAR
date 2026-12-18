import Foundation

public struct AgenticBarConfig: Codable, Equatable {
    public var pollIntervalSeconds: TimeInterval
    public var openTouchBarHotKey: String
    public var expandedAutoCloseSeconds: TimeInterval
    public var animationsEnabled: Bool

    public static let `default` = AgenticBarConfig(pollIntervalSeconds: 1.0)

    public init(pollIntervalSeconds: TimeInterval,
                openTouchBarHotKey: String = GlobalHotKey.default.canonicalString,
                expandedAutoCloseSeconds: TimeInterval = SessionTiming.expandedAutoCloseDelay,
                animationsEnabled: Bool = true) {
        self.pollIntervalSeconds = pollIntervalSeconds
        self.openTouchBarHotKey = openTouchBarHotKey
        self.expandedAutoCloseSeconds = expandedAutoCloseSeconds
        self.animationsEnabled = animationsEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case pollIntervalSeconds
        case openTouchBarHotKey
        case expandedAutoCloseSeconds
        case animationsEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pollIntervalSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .pollIntervalSeconds) ?? 1.0
        openTouchBarHotKey = try container.decodeIfPresent(String.self, forKey: .openTouchBarHotKey)
            ?? GlobalHotKey.default.canonicalString
        expandedAutoCloseSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .expandedAutoCloseSeconds)
            ?? SessionTiming.expandedAutoCloseDelay
        animationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .animationsEnabled) ?? true
    }

    /// v2 never replaces or reorders the real Control Strip. Older v1 config
    /// files may still contain `rightSideControls`; it is intentionally ignored.
    public func normalized() -> AgenticBarConfig {
        let trimmedHotKey = openTouchBarHotKey.trimmingCharacters(in: .whitespaces)
        let hotKey = GlobalHotKey.parse(trimmedHotKey)?.canonicalString ?? GlobalHotKey.default.canonicalString
        return AgenticBarConfig(
            pollIntervalSeconds: max(1.0, pollIntervalSeconds),
            openTouchBarHotKey: hotKey,
            expandedAutoCloseSeconds: min(60, max(3, expandedAutoCloseSeconds)),
            animationsEnabled: animationsEnabled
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

    public func save(_ config: AgenticBarConfig) {
        write(config)
    }

    private func write(_ config: AgenticBarConfig) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config.normalized()) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
