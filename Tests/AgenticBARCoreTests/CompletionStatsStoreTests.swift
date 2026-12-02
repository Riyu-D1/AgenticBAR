import Foundation
import Testing
@testable import AgenticBARCore

struct CompletionStatsStoreTests {
    @Test func storePersistsOnlyTodayCompletionEvents() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("completions.json")
        let store = CompletionStatsStore(fileURL: fileURL)
        let now = Date()
        let today = SessionCompletion(sessionID: "today", finishedAt: now)
        let old = SessionCompletion(sessionID: "old", finishedAt: now.addingTimeInterval(-172_800))

        store.save([today, old], now: now)

        #expect(store.load(now: now) == [today])
    }
}
