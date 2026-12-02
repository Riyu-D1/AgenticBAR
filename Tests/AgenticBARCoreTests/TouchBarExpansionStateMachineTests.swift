import Foundation
import Testing
@testable import AgenticBARCore

struct TouchBarExpansionStateMachineTests {
    @Test func trayTapExpandsWithAnAutomaticCloseDeadline() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()

        machine.expand(now: start, timeout: 8)

        #expect(machine.isExpanded)
        #expect(machine.closesAt == start.addingTimeInterval(8))
    }

    @Test func userActionCollapsesImmediately() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        machine.userActed()

        #expect(!machine.isExpanded)
        #expect(machine.closesAt == nil)
    }


    @Test func sessionTapDrillsIntoDetailAndBackReturnsToList() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        machine.drillIntoSession("session-one", now: start.addingTimeInterval(2))
        #expect(machine.page == .detail(sessionID: "session-one"))
        #expect(machine.closesAt == start.addingTimeInterval(10))

        machine.backToList(now: start.addingTimeInterval(4))
        #expect(machine.page == .list)
        #expect(machine.closesAt == start.addingTimeInterval(12))
        #expect(machine.isExpanded)
    }

    @Test func navigationResetsIdleDeadlineWithoutClosing() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        machine.noteInteraction(now: start.addingTimeInterval(7))

        #expect(machine.isExpanded)
        #expect(machine.closesAt == start.addingTimeInterval(15))
    }

    @Test func waitingApprovalPausesAutoCollapse() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        let pausedTimeout = machine.handleTimeout(now: start.addingTimeInterval(9), isPaused: true)
        #expect(!pausedTimeout)
        #expect(machine.isExpanded)
        let activeTimeout = machine.handleTimeout(now: start.addingTimeInterval(9), isPaused: false)
        #expect(activeTimeout)
        #expect(!machine.isExpanded)
    }

    @Test func timeoutCollapsesOnlyAtTheDeadline() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        let beforeDeadline = machine.handleTimeout(now: start.addingTimeInterval(7.99))
        #expect(!beforeDeadline)
        #expect(machine.isExpanded)
        let atDeadline = machine.handleTimeout(now: start.addingTimeInterval(8))
        #expect(atDeadline)
        #expect(!machine.isExpanded)
    }

    @Test func losingAllSessionsCollapses() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        machine.sessionsBecameEmpty()

        #expect(!machine.isExpanded)
    }

    @Test func expandingAgainStartsAFreshDeadline() {
        let start = Date(timeIntervalSince1970: 100)
        var machine = TouchBarExpansionStateMachine()
        machine.expand(now: start, timeout: 8)

        machine.expand(now: start.addingTimeInterval(4), timeout: 8)

        #expect(machine.closesAt == start.addingTimeInterval(12))
    }
}
