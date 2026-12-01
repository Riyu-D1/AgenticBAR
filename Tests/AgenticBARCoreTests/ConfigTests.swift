import Foundation
import Testing
@testable import AgenticBARCore

struct ConfigTests {
    @Test func createsDefaultConfigOnFirstLoad() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("config.json")

        let config = ConfigStore(fileURL: fileURL).load()

        #expect(config == .default.normalized())
        #expect(FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func normalizesControlOrderDuplicatesAndPollInterval() throws {
        let json = """
        {
          "rightSideControls": ["mute", "volumeUp", "mute", "unknown"],
          "pollIntervalSeconds": 0.2
        }
        """
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config.rightSideControls == [.volumeUp, .mute])
        #expect(config.pollIntervalSeconds == 1.0)
    }

    @Test func emptyControlListMeansNoPinnedControls() throws {
        let json = #"{"rightSideControls":[],"pollIntervalSeconds":2}"#
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config.rightSideControls == [])
        #expect(config.pollIntervalSeconds == 2)
    }

    @Test func invalidConfigFallsBackToDefault() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("config.json")
        try Data("not json".utf8).write(to: fileURL)

        #expect(ConfigStore(fileURL: fileURL).load() == .default.normalized())
    }
}
