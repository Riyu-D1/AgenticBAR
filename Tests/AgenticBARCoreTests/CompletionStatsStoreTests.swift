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

    @Test func poisonedDuplicateEventsCollapseToOnePerOpaqueKey() throws {
        // Migration for builds that recorded a completion on every return to
        // the prompt: one session id must count at most once per day.
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("completions.json")
        let store = CompletionStatsStore(fileURL: fileURL)
        let now = Date()
        let events = (0..<12).map { index in
            SessionCompletion(
                sessionID: "devin-terminal-window-4013",
                finishedAt: now.addingTimeInterval(TimeInterval(index))
            )
        }

        store.save(events, now: now)

        #expect(store.load(now: now).count == 1)
    }
}
