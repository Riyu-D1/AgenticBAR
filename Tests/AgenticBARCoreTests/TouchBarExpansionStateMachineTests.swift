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
