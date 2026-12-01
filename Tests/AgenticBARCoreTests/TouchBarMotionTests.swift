import Testing
@testable import AgenticBARCore

struct TouchBarMotionTests {
    @Test func workingMapsToBreathingMarkAndShimmeringPill() {
        let plan = TouchBarAnimationPlanner.plan(for: .working, reduceMotion: false)
        #expect(plan.mark == .breathe)
        #expect(plan.pill == .shimmer)
        #expect(plan.approval == .still)
        #expect(plan.sessionTransition == .crossfade)
    }

    @Test func waitingApprovalMapsToAmberPulseAndSlidingButtons() {
        let plan = TouchBarAnimationPlanner.plan(for: .waitingApproval, reduceMotion: false)
        #expect(plan.mark == .pulseAmber)
        #expect(plan.approval == .slideIn)
        #expect(plan.pill == .still)
    }

    @Test func doneMapsToOneShotCheckFlourish() {
        let plan = TouchBarAnimationPlanner.plan(for: .done, reduceMotion: false)
        #expect(plan.mark == .checkFlourish)
        #expect(plan.pill == .still)
        #expect(plan.approval == .still)
    }

    @Test func idleIsCalmButSessionChangesStillCrossfade() {
        let plan = TouchBarAnimationPlanner.plan(for: .idle, reduceMotion: false)
        #expect(plan.mark == .still)
        #expect(plan.pill == .still)
        #expect(plan.sessionTransition == .crossfade)
    }

    @Test(arguments: [SessionState.working, .waitingApproval, .done, .idle])
    func reduceMotionDisablesEveryAnimation(state: SessionState) {
        #expect(TouchBarAnimationPlanner.plan(for: state, reduceMotion: true) == .reducedMotion)
    }

    @Test func aggregateStatePrioritizesApprovalThenWorkingThenDone() {
        let idle = session(id: "idle", state: .idle)
        let working = session(id: "working", state: .working)
        let done = session(id: "done", state: .done)
        let waiting = session(id: "waiting", state: .waitingApproval)

        #expect(TouchBarAnimationPlanner.aggregateState(sessions: [idle], approvalSession: nil) == .idle)
        #expect(TouchBarAnimationPlanner.aggregateState(sessions: [idle, done], approvalSession: nil) == .done)
        #expect(TouchBarAnimationPlanner.aggregateState(sessions: [done, working], approvalSession: nil) == .working)
        #expect(TouchBarAnimationPlanner.aggregateState(sessions: [working, waiting], approvalSession: waiting) == .waitingApproval)
    }

    private func session(id: String, state: SessionState) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "test",
            taskName: "Task \(id)",
            state: state,
            windowID: 1,
            tty: nil
        )
    }
}
