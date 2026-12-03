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

    @Test func normalizesPollInterval() throws {
        let json = #"{"pollIntervalSeconds":0.2}"#
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config.pollIntervalSeconds == 1.0)
    }

    @Test func v1ControlStripSettingsAreIgnored() throws {
        let json = """
        {
          "rightSideControls": ["mute", "volumeUp"],
          "pollIntervalSeconds": 2
        }
        """
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config == AgenticBarConfig(pollIntervalSeconds: 2))
    }


    @Test func customOpenTouchBarHotKeyIsPreservedAndCanonicalized() throws {
        let json = #"{"openTouchBarHotKey":"control+option+d"}"#
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config.openTouchBarHotKey == "ctrl+opt+D")
    }

    @Test func invalidOpenTouchBarHotKeyFallsBackToDefault() throws {
        let json = #"{"openTouchBarHotKey":"not-a-key"}"#
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()

        #expect(config.openTouchBarHotKey == GlobalHotKey.default.canonicalString)
    }

    @Test func expandedAutoCloseDefaultsToEightSecondsAndIsClamped() throws {
        #expect(AgenticBarConfig.default.normalized().expandedAutoCloseSeconds == 8)

        let low = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(#"{"expandedAutoCloseSeconds":1}"#.utf8)).normalized()
        let high = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(#"{"expandedAutoCloseSeconds":120}"#.utf8)).normalized()
        #expect(low.expandedAutoCloseSeconds == 3)
        #expect(high.expandedAutoCloseSeconds == 60)
    }

    @Test func animationsPreferenceDefaultsOnAndRoundTrips() throws {
        #expect(AgenticBarConfig.default.animationsEnabled)
        let json = #"{"animationsEnabled":false}"#
        let config = try JSONDecoder().decode(AgenticBarConfig.self, from: Data(json.utf8)).normalized()
        #expect(!config.animationsEnabled)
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
