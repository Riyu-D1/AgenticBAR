import Foundation
import Testing
@testable import AgenticBARCore

struct TouchBarAppearanceTests {
    @Test func emptyOrIdleSessionsUseADimQuietTrayButton() {
        let empty = TouchBarAppearancePlanner.trayAppearance(sessions: [], reduceMotion: false)
        #expect(empty.tintStyle == .inactive)
        #expect(empty.opacity < 0.7)
        #expect(!empty.pulse)
        #expect(empty.badgeCount == nil)

        let idle = TouchBarAppearancePlanner.trayAppearance(
            sessions: [session(id: "idle", state: .idle)],
            reduceMotion: false
        )
        #expect(idle.tintStyle == .inactive)
        #expect(!idle.pulse)
    }

    @Test func workingSessionsPulseTheTrayButtonUnlessReduceMotionIsOn() {
        let appearance = TouchBarAppearancePlanner.trayAppearance(
            sessions: [session(id: "working", state: .working)],
            reduceMotion: false
        )
        #expect(appearance.tintStyle == .active)
        #expect(appearance.pulse)

        let reduced = TouchBarAppearancePlanner.trayAppearance(
            sessions: [session(id: "working", state: .working)],
            reduceMotion: true
        )
        #expect(reduced.tintStyle == .active)
        #expect(!reduced.pulse)
        #expect(reduced.opacity == 1)
    }

    @Test func approvalWinsOverWorkingAndUsesAmberWithoutPulsing() {
        let appearance = TouchBarAppearancePlanner.trayAppearance(
            sessions: [
                session(id: "working", state: .working),
                session(id: "waiting", state: .waitingApproval)
            ],
            reduceMotion: false
        )
        #expect(appearance.tintStyle == .attention)
        #expect(!appearance.pulse)
        #expect(appearance.badgeCount == 2)
    }

    @Test func doneDoesNotLookLikeActiveWork() {
        let appearance = TouchBarAppearancePlanner.trayAppearance(
            sessions: [session(id: "done", state: .done)],
            reduceMotion: false
        )
        #expect(appearance.tintStyle == .inactive)
        #expect(!appearance.pulse)
    }

    @Test func sessionSegmentTitleContainsTaskStateAndElapsedTime() {
        let title = TouchBarAppearancePlanner.segmentTitle(for: session(
            id: "one",
            state: .working,
            task: "Migration tests",
            elapsedSeconds: 754
        ))
        #expect(title.contains("Migration tests"))
        #expect(title.contains("working"))
        #expect(title.contains("12m"))
    }

    @Test func statsTextCountsStatesAndIncludesSelectedModelWhenReported() {
        let stats = TouchBarAppearancePlanner.statsText(
            sessions: [
                session(id: "work-one", state: .working),
                session(id: "work-two", state: .working),
                session(id: "wait", state: .waitingApproval),
                session(id: "done", state: .done),
                session(id: "idle", state: .idle)
            ],
            selectedSession: session(id: "wait", state: .waitingApproval, modelName: "swe-2.1-max")
        )
        #expect(stats.contains("2 running"))
        #expect(stats.contains("1 waiting"))
        #expect(stats.contains("1 done"))
        #expect(stats.contains("swe-2.1-max"))
        #expect(!stats.contains("idle"))

        let quietStats = TouchBarAppearancePlanner.statsText(
            sessions: [session(id: "quiet", state: .idle)],
            selectedSession: nil
        )
        #expect(quietStats.contains("0 running"))
        #expect(quietStats.contains("0 waiting"))
        #expect(quietStats.contains("0 done"))
        #expect(quietStats.contains("1 idle"))
    }

    @Test func elapsedFormattingIsCompact() {
        #expect(TouchBarAppearancePlanner.compactElapsed(nil) == "—")
        #expect(TouchBarAppearancePlanner.compactElapsed(20) == "<1m")
        #expect(TouchBarAppearancePlanner.compactElapsed(60) == "1m")
        #expect(TouchBarAppearancePlanner.compactElapsed(754) == "12m")
        #expect(TouchBarAppearancePlanner.compactElapsed(3_900) == "1h05m")
    }

    private func session(id: String,
                         state: SessionState,
                         task: String = "Fixture task",
                         elapsedSeconds: TimeInterval? = nil,
                         modelName: String? = nil) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "test",
            taskName: task,
            state: state,
            windowID: 1,
            tty: nil,
            elapsedSeconds: elapsedSeconds,
            modelName: modelName
        )
    }
}
