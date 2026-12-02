import Foundation
import Testing
@testable import AgenticBARCore

struct SessionStatsTests {
    @Test func summaryCountsLiveStatesDoneTodayActiveTimeAndModel() {
        let now = Date(timeIntervalSince1970: 10_000)
        let summary = SessionStatsPlanner.summary(
            sessions: [
                session(id: "working-one", state: .working, elapsed: 600, model: "swe-2.1-max"),
                session(id: "working-two", state: .working, elapsed: 1_200),
                session(id: "waiting", state: .waitingApproval, elapsed: 60),
                session(id: "idle", state: .idle, elapsed: 240)
            ],
            completions: [
                SessionCompletion(sessionID: "done-one", finishedAt: now),
                SessionCompletion(sessionID: "done-two", finishedAt: now.addingTimeInterval(-3_600)),
                SessionCompletion(sessionID: "old", finishedAt: now.addingTimeInterval(-86_400))
            ],
            selectedSession: nil,
            now: now,
            calendar: Calendar(identifier: .gregorian)
        )

        #expect(summary.running == 2)
        #expect(summary.waiting == 1)
        #expect(summary.doneToday == 2)
        #expect(summary.totalActiveSeconds == 2_100)
        #expect(summary.modelName == "swe-2.1-max")
        #expect(TouchBarAppearancePlanner.statsText(summary: summary).contains("2 done today"))
    }

    @Test func visibleDoneStateCountsWhenCompletionEventIsUnavailable() {
        let now = Date(timeIntervalSince1970: 10_000)
        let summary = SessionStatsPlanner.summary(
            sessions: [session(id: "done", state: .done, elapsed: 30)],
            completions: [],
            selectedSession: nil,
            now: now
        )

        #expect(summary.doneToday == 1)
    }

    private func session(id: String,
                         state: SessionState,
                         elapsed: TimeInterval,
                         model: String? = nil) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "test",
            taskName: "Task \(id)",
            state: state,
            windowID: 1,
            tty: nil,
            elapsedSeconds: elapsed,
            modelName: model,
            lastActivity: "Fixture step"
        )
    }
}
