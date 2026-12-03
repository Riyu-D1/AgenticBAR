import Foundation
import Testing
@testable import AgenticBARCore

struct SessionTrackerTests {
    @Test func sortsSessionsAndInitiallyFocusesWaitingSession() {
        var tracker = SessionTracker()
        tracker.update([
            session(id: "idle", windowID: 20, state: .idle),
            session(id: "waiting", windowID: 10, state: .waitingApproval),
            session(id: "working", windowID: 30, state: .working)
        ])

        #expect(tracker.sessions.map(\.id) == ["waiting", "idle", "working"])
        #expect(tracker.focusedSessionID == "waiting")
    }

    @Test func tapFocusesAnotherSessionThenCyclesWhenTappedAgain() {
        var tracker = SessionTracker()
        tracker.update([
            session(id: "one", windowID: 1, state: .idle),
            session(id: "two", windowID: 2, state: .working),
            session(id: "three", windowID: 3, state: .idle)
        ])

        #expect(tracker.focusedSessionID == "one")
        tracker.tap(sessionID: "two")
        #expect(tracker.focusedSessionID == "two")
        tracker.tap(sessionID: "two")
        #expect(tracker.focusedSessionID == "three")
        tracker.tap(sessionID: "three")
        #expect(tracker.focusedSessionID == "one")
    }

    @Test func focusSurvivesUpdatesAndMovesWhenSessionDisappears() {
        var tracker = SessionTracker()
        tracker.update([
            session(id: "one", windowID: 1, state: .idle),
            session(id: "two", windowID: 2, state: .working)
        ])
        tracker.tap(sessionID: "two")

        tracker.update([
            session(id: "one", windowID: 1, state: .waitingApproval),
            session(id: "two", windowID: 2, state: .idle)
        ])
        #expect(tracker.focusedSessionID == "two")

        tracker.update([session(id: "one", windowID: 1, state: .waitingApproval)])
        #expect(tracker.focusedSessionID == "one")
    }

    @Test func approvalSessionPrefersFocusedWaitingSession() {
        var tracker = SessionTracker()
        tracker.update([
            session(id: "waiting-one", windowID: 1, state: .waitingApproval),
            session(id: "waiting-two", windowID: 2, state: .waitingApproval)
        ])
        #expect(tracker.approvalSession?.id == "waiting-one")

        tracker.tap(sessionID: "waiting-two")
        #expect(tracker.approvalSession?.id == "waiting-two")
    }

    @Test func approvalSessionFallsBackToFirstWaitingSession() {
        var tracker = SessionTracker()
        tracker.update([
            session(id: "focused-working", windowID: 1, state: .working),
            session(id: "waiting", windowID: 2, state: .waitingApproval)
        ])
        tracker.tap(sessionID: "focused-working")
        #expect(tracker.approvalSession?.id == "waiting")
    }


    @Test func workingToIdleInLiveProcessIsIdleAndNotCompletion() {
        var tracker = SessionTracker()
        let start = Date(timeIntervalSince1970: 100)
        tracker.update([session(id: "one", windowID: 1, state: .working)], now: start)
        tracker.update([
            session(id: "one", windowID: 1, state: .idle, elapsedSeconds: 754, modelName: "swe-2.1-max")
        ], now: start.addingTimeInterval(1))

        // Returning to the prompt is not a finished run. The session must
        // settle to idle immediately and no completion may be recorded.
        #expect(tracker.sessions.first?.state == .idle)
        #expect(tracker.completionEventCount == 0)
        #expect(tracker.completionEvents.isEmpty)
        #expect(tracker.sessions.first?.elapsedSeconds == 754)
        #expect(tracker.sessions.first?.modelName == "swe-2.1-max")
    }

    @Test func recordCompletionCountsEachOpaqueProcessKeyOnce() {
        var tracker = SessionTracker()
        let now = Date(timeIntervalSince1970: 300)
        tracker.recordCompletion(SessionCompletion(sessionID: "pid4013@ttys003", finishedAt: now))
        tracker.recordCompletion(SessionCompletion(sessionID: "pid4013@ttys003", finishedAt: now.addingTimeInterval(60)))
        tracker.recordCompletion(SessionCompletion(sessionID: "pid5200@ttys004", finishedAt: now))

        #expect(tracker.completionEventCount == 2)
        #expect(tracker.completionEvents.map(\.sessionID) == ["pid4013@ttys003", "pid5200@ttys004"])
    }

    @Test func waitingApprovalToIdleDoesNotCountAsDone() {
        var tracker = SessionTracker()
        let start = Date(timeIntervalSince1970: 200)
        tracker.update([session(id: "one", windowID: 1, state: .waitingApproval)], now: start)
        tracker.update([session(id: "one", windowID: 1, state: .idle)], now: start.addingTimeInterval(1))

        #expect(tracker.sessions.first?.state == .idle)
    }

    private func session(id: String,
                         windowID: Int,
                         state: SessionState,
                         elapsedSeconds: TimeInterval? = nil,
                         modelName: String? = nil) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "test",
            taskName: "Task \(id)",
            state: state,
            windowID: windowID,
            tty: nil,
            elapsedSeconds: elapsedSeconds,
            modelName: modelName
        )
    }
}
