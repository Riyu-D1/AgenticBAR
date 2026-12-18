import AppKit
import Foundation
import Testing
@testable import AgenticBARCore

@Suite(.serialized)
struct TrayTapTests {
    @Test @MainActor func installLeavesARealButtonTargetAndActionInPlace() throws {
        let controller = TouchBarController()
        guard controller.setEnabled(true) else {
            Issue.record("System tray APIs are unavailable on this machine")
            return
        }
        defer { controller.shutdown() }

        let button = try #require(controller.trayButtonForTesting)
        #expect(button.target != nil)
        #expect(button.action != nil)
        #expect(button.target is SystemTrayTouchBarController)
    }

    @Test @MainActor func simulatedSendActionExpandsAndCollapsesTheLiveController() throws {
        let controller = TouchBarController()
        guard controller.setEnabled(true) else {
            Issue.record("System tray APIs are unavailable on this machine")
            return
        }
        defer { controller.shutdown() }

        let session = AgentSession(
            id: "fixture-session",
            sourceName: "fixture",
            taskName: "Fixture tap regression",
            state: .working,
            windowID: 1,
            tty: nil,
            elapsedSeconds: 120,
            modelName: "fixture-model"
        )
        controller.show(TouchBarController.Input(
            sessions: [session],
            selectedSessionID: session.id,
            approvalSession: nil,
            stats: SessionStatsSummary(
                running: 1,
                waiting: 0,
                doneToday: 0,
                totalActiveSeconds: 120,
                modelName: session.modelName
            ),
            status: .sessions,
            autoCloseSeconds: 8,
            completionEventCount: 0,
            reduceMotion: true
        ))

        let button = try #require(controller.trayButtonForTesting)
        let target = try #require(button.target)
        let action = try #require(button.action)

        button.sendAction(action, to: target)
        #expect(controller.expandedControllerForTesting.isExpanded)

        button.sendAction(action, to: target)
        #expect(!controller.expandedControllerForTesting.isExpanded)
    }
}
