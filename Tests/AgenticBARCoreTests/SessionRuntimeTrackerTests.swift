import Foundation
import Testing
@testable import AgenticBARCore

struct SessionRuntimeTrackerTests {
    private let key = "pid4013@ttys003"

    @Test func newProcessClockStartsAtZeroNotProcessAge() {
        var tracker = SessionRuntimeTracker()
        let now = Date(timeIntervalSince1970: 1_000)
        // Even if the devin process has existed for 17+ hours, a newly seen
        // pid+tty clock must start at zero rather than adopting etime.
        let update = tracker.update(
            sessions: [session(state: .idle)],
            liveProcessKeys: [key],
            now: now
        )

        #expect(update.sessions.first?.elapsedSeconds == 0)
        #expect(update.sessions.first?.timeSource == .workingClock)
    }

    @Test func workingAccumulatesAndIdleDoesNotIncrement() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 1_000)

        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start)
        let afterWork = tracker.update(
            sessions: [session(state: .working)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(10)
        )
        #expect(afterWork.sessions.first?.elapsedSeconds == 10)

        _ = tracker.update(
            sessions: [session(state: .idle)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(20)
        )
        let afterIdle = tracker.update(
            sessions: [session(state: .idle)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(300)
        )
        // 280 seconds passed at the prompt; none of it is working time.
        #expect(afterIdle.sessions.first?.elapsedSeconds == 10)

        let backToWork = tracker.update(
            sessions: [session(state: .working)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(320)
        )
        #expect(backToWork.sessions.first?.elapsedSeconds == 10)
        let moreWork = tracker.update(
            sessions: [session(state: .waitingApproval)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(340)
        )
        #expect(moreWork.sessions.first?.elapsedSeconds == 30)
    }

    @Test func workingToIdleInLiveProcessIsNotCompletion() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 2_000)
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start)
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start.addingTimeInterval(30))
        let idleUpdate = tracker.update(
            sessions: [session(state: .idle)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(60)
        )

        #expect(idleUpdate.newCompletions.isEmpty)
    }

    @Test func processExitAfterWorkIsCompletionAndNeverDoubleCounted() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 3_000)
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start)
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start.addingTimeInterval(30))

        let exitUpdate = tracker.update(
            sessions: [],
            liveProcessKeys: [],
            now: start.addingTimeInterval(90)
        )
        #expect(exitUpdate.newCompletions.count == 1)
        #expect(exitUpdate.newCompletions.first?.sessionID == key)

        // Later polls, even across relaunch with the same completed key set,
        // must never count the same pid twice.
        let trackerAfterRelaunch = SessionRuntimeTracker(
            savedClocks: exitUpdate.clockValues,
            completedProcessKeys: [key],
            now: start.addingTimeInterval(100)
        )
        var relaunched = trackerAfterRelaunch
        let relaunchUpdate = relaunched.update(sessions: [], liveProcessKeys: [], now: start.addingTimeInterval(110))
        #expect(relaunchUpdate.newCompletions.isEmpty)
    }

    @Test func exitWithoutWorkIsNotCompletion() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 4_000)
        _ = tracker.update(sessions: [session(state: .idle)], liveProcessKeys: [key], now: start)
        let exitUpdate = tracker.update(sessions: [], liveProcessKeys: [], now: start.addingTimeInterval(60))
        #expect(exitUpdate.newCompletions.isEmpty)
    }

    @Test func tuiReportedFinishCountsOnceWhileProcessLives() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 5_000)
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start)
        let finished = tracker.update(
            sessions: [session(state: .idle, didReportCompletion: true)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(30)
        )
        #expect(finished.newCompletions.count == 1)

        let stillIdle = tracker.update(
            sessions: [session(state: .idle, didReportCompletion: true)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(60)
        )
        #expect(stillIdle.newCompletions.isEmpty)
    }

    @Test func tuiTimerSeedsFirstSeenClockAndKeepsAccumulating() {
        var tracker = SessionRuntimeTracker()
        let start = Date(timeIntervalSince1970: 6_000)
        // First seen mid-turn: Devin's own timer is the only truthful
        // evidence of work that predates AgenticBAR.
        let seeded = tracker.update(
            sessions: [session(state: .working, tuiTimerSeconds: 4_020)],
            liveProcessKeys: [key],
            now: start
        )
        #expect(seeded.sessions.first?.elapsedSeconds == 4_020)
        #expect(seeded.sessions.first?.timeSource == .tuiTimer)

        // The timer resets every turn, so the clock must keep accumulating
        // rather than jumping backwards when a new turn starts.
        let later = tracker.update(
            sessions: [session(state: .working, tuiTimerSeconds: 5)],
            liveProcessKeys: [key],
            now: start.addingTimeInterval(30)
        )
        #expect(later.sessions.first?.elapsedSeconds == 4_050)
        #expect(later.sessions.first?.timeSource == .workingClock)
    }

    @Test func clockValuesPersistAcrossRelaunch() {
        let start = Date(timeIntervalSince1970: 7_000)
        var tracker = SessionRuntimeTracker()
        _ = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start)
        let update = tracker.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start.addingTimeInterval(42))
        #expect(update.clockValues[key] == 42)

        var relaunched = SessionRuntimeTracker(savedClocks: update.clockValues, now: start.addingTimeInterval(50))
        let resumed = relaunched.update(sessions: [session(state: .working)], liveProcessKeys: [key], now: start.addingTimeInterval(50))
        #expect(resumed.sessions.first?.elapsedSeconds == 42)
    }

    private func session(state: SessionState,
                         tuiTimerSeconds: TimeInterval? = nil,
                         didReportCompletion: Bool = false) -> AgentSession {
        AgentSession(
            id: "fixture-session",
            sourceName: "fixture",
            taskName: "Fixture task",
            state: state,
            windowID: 1,
            tty: "/dev/ttys003",
            processKey: key,
            tuiTimerSeconds: tuiTimerSeconds,
            didReportCompletion: didReportCompletion
        )
    }
}
