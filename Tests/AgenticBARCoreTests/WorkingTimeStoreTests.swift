import Foundation
import Testing
@testable import AgenticBARCore

struct WorkingTimeStoreTests {
    @Test func storePersistsOnlyOpaqueKeysAndSecondCounts() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("working-times.json")
        let store = WorkingTimeStore(fileURL: fileURL)

        store.save(["pid4013@ttys003": 3_720, "pid5200@ttys004": 61])

        #expect(store.load() == ["pid4013@ttys003": 3_720, "pid5200@ttys004": 61])
        let raw = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(!raw.contains("task"))
        #expect(!raw.contains("devin-terminal-window"))
    }

    @Test func corruptedOrMissingStoreLoadsEmpty() {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("working-times.json")
        #expect(WorkingTimeStore(fileURL: fileURL).load().isEmpty)
    }
}
