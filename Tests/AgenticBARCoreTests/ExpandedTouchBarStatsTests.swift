import AppKit
import Foundation
import Testing
@testable import AgenticBARCore

@Suite(.serialized)
struct ExpandedTouchBarStatsTests {
    @Test @MainActor func statsItemIsPresentOnListPage() {
        let controller = ExpandedTouchBarController()
        controller.update(input(sessions: [fixtureSession(id: "one", windowID: 1)], selectedID: "one"))

        let identifiers = controller.itemIdentifiers().map(\.rawValue)
        #expect(identifiers.contains("dev.agenticbar.expanded.stats"))
        #expect(identifiers.contains("dev.agenticbar.expanded.session-list"))
    }

    @Test @MainActor func statsItemIsPresentOnDetailPage() {
        let controller = ExpandedTouchBarController()
        controller.update(input(sessions: [fixtureSession(id: "one", windowID: 1)], selectedID: "one"))
        controller.expand()
        defer { controller.collapse() }
        controller.drillIntoSession("one")

        let identifiers = controller.itemIdentifiers().map(\.rawValue)
        #expect(identifiers.contains("dev.agenticbar.expanded.stats"))
        #expect(identifiers.contains("dev.agenticbar.expanded.detail"))
        #expect(identifiers.contains("dev.agenticbar.expanded.navigation"))
    }

    @Test @MainActor func statsItemIsPresentWithOneAndThreeSessions() {
        let controller = ExpandedTouchBarController()
        controller.update(input(sessions: [fixtureSession(id: "one", windowID: 1)], selectedID: "one"))
        #expect(controller.itemIdentifiers().map(\.rawValue).contains("dev.agenticbar.expanded.stats"))

        controller.update(input(sessions: [
            fixtureSession(id: "one", windowID: 1),
            fixtureSession(id: "two", windowID: 2),
            fixtureSession(id: "three", windowID: 3)
        ], selectedID: "one"))
        #expect(controller.itemIdentifiers().map(\.rawValue).contains("dev.agenticbar.expanded.stats"))
    }

    @Test func statsTextWidthForRealisticContentFitsBar() {
        // List page: the full string with every parsed fact.
        let fullText = "1 running · 0 waiting · 1 done today · 3h12m working · SWE-2.1 Max · bypass · ctx 174k/262k 66%"
        let fullMeasured = ExpandedTouchBarController.measureStatsTextWidth(fullText)
        #expect(TouchBarLayoutPlanner.fitsListLayout(measuredStatsTextWidth: fullMeasured))

        // Detail page: compact cluster; the detail subtitle carries the facts.
        let compactText = "1 running · 0 waiting · 1 done today · 3h12m working"
        let compactMeasured = ExpandedTouchBarController.measureStatsTextWidth(compactText)
        #expect(TouchBarLayoutPlanner.fitsDetailLayout(measuredStatsTextWidth: compactMeasured))
    }

    @Test @MainActor func rowSelectionDrillsIntoCorrectDetailAndBackReturnsToList() {
        let sessions = [
            fixtureSession(id: "zero", windowID: 10),
            fixtureSession(id: "middle", windowID: 11),
            fixtureSession(id: "last", windowID: 12)
        ]
        let controller = ExpandedTouchBarController()
        controller.update(input(sessions: sessions, selectedID: "zero"))
        controller.expand()
        defer { controller.collapse() }

        for session in sessions {
            controller.sessionScrubberController.scrubber(
                controller.sessionScrubberController.scrubber,
                didSelectItemAt: sessions.firstIndex(of: session) ?? 0
            )
            #expect(controller.currentPage == .detail(sessionID: session.id))
            controller.handleNavigation()
            #expect(controller.currentPage == .list)
        }
    }

    private func input(sessions: [AgentSession], selectedID: String?) -> ExpandedTouchBarInput {
        ExpandedTouchBarInput(
            sessions: sessions,
            selectedSessionID: selectedID,
            approvalSession: nil,
            stats: SessionStatsSummary(
                running: 1, waiting: 0, doneToday: 0,
                totalActiveSeconds: 120, modelName: "SWE-2.1 Max",
                permissionMode: "bypass",
                contextTokensUsed: 174_000, contextTokenLimit: 262_000, contextUsagePercent: 66
            ),
            status: .sessions,
            reduceMotion: true
        )
    }

    private func fixtureSession(id: String, windowID: Int) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "fixture",
            taskName: "Fixture task",
            state: .working,
            windowID: windowID,
            tty: nil,
            elapsedSeconds: 120,
            processKey: "pid1@ttys001"
        )
    }
}
