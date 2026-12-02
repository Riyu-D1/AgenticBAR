import Foundation
import Testing
@testable import AgenticBARCore

struct DevinStatusLineParserTests {
    // Fixture based on the real idle tail reported from the physical machine:
    // prompt at rest, model/mode line and context line visible.
    private static let idleTail = """
    ✓ Followed RUN-AGENTICBAR.md section 4

    ❭

    SWE-2.1 Max · bypass
    Context: 174k / 262k tokens (66%)
    """

    // Captured shape of the real working tail: the spinner line carries
    // Devin's own turn timer, and model/mode/context share one status line.
    private static let workingTail = """
    ⠸ Running tools · 22m 51s (esc twice to interrupt)
    ───────────────────────────────────────────────────────────────
    ❭ Guide Devin while it works
    ───────────────────────────────────────────────────────────────
    SWE-2.1 Max · normal                                 Context: 91k / 262k tokens (34%)
    """

    private static let approvalTail = """
    Allow
    Bypass mode
    Deny
    ↑↓ select · 1-4 scope · esc cancel
    ───────────────────────────────────────────────────────────────
    SWE-2 Flash High · bypass                            Context: 200k / 262k tokens (76%)
    """

    @Test func parsesIdleTailStatusFacts() {
        let status = DevinStatusLineParser.parse(visibleBuffer: Self.idleTail)

        #expect(status.modelName == "SWE-2.1 Max")
        #expect(status.permissionMode == "bypass")
        #expect(status.contextTokensUsed == 174_000)
        #expect(status.contextTokenLimit == 262_000)
        #expect(status.contextUsagePercent == 66)
        #expect(status.runTimerSeconds == nil)
        #expect(!status.didReportCompletion)
    }

    @Test func parsesWorkingTailWithNormalModeAndTuiTimer() {
        let status = DevinStatusLineParser.parse(visibleBuffer: Self.workingTail)

        #expect(status.modelName == "SWE-2.1 Max")
        #expect(status.permissionMode == "normal")
        #expect(status.contextTokensUsed == 91_000)
        #expect(status.contextUsagePercent == 34)
        #expect(status.runTimerSeconds == 1_371)
    }

    @Test func parsesApprovalTailWithDifferentModel() {
        let status = DevinStatusLineParser.parse(visibleBuffer: Self.approvalTail)

        #expect(status.modelName == "SWE-2 Flash High")
        #expect(status.permissionMode == "bypass")
        #expect(status.contextTokensUsed == 200_000)
        #expect(status.contextTokenLimit == 262_000)
        #expect(status.contextUsagePercent == 76)
    }

    @Test func missingFactsStayNilRatherThanInvented() {
        let status = DevinStatusLineParser.parse(visibleBuffer: "❭ Ask Devin anything")

        #expect(status.modelName == nil)
        #expect(status.permissionMode == nil)
        #expect(status.contextTokensUsed == nil)
        #expect(status.contextTokenLimit == nil)
        #expect(status.contextUsagePercent == nil)
        #expect(status.runTimerSeconds == nil)
    }

    @Test func hourScaleTuiTimerParses() {
        let tail = """
        ⠸ Thinking · 1h 7m 3s (esc twice to interrupt)
        SWE-2.1 Max · bypass                               Context: 99k / 262k tokens (38%)
        """
        let status = DevinStatusLineParser.parse(visibleBuffer: tail)
        #expect(status.runTimerSeconds == 4_023)
    }

    @Test func sharedStatusLineModeIsNotSwallowedByContext() {
        let tail = """
        ❭ Guide Devin while it works
        SWE-2.1 Max · bypass                               Context: 99k / 262k tokens (38%)
        """
        let status = DevinStatusLineParser.parse(visibleBuffer: tail)
        #expect(status.modelName == "SWE-2.1 Max")
        #expect(status.permissionMode == "bypass")
        #expect(status.contextTokensUsed == 99_000)
        #expect(status.contextUsagePercent == 38)
    }

    @Test func arbitraryDurationsInTranscriptAreNotRunTimers() {
        let tail = """
        ✓ Waited 5m for tests
        SWE-2.1 Max · bypass
        """
        #expect(DevinStatusLineParser.parse(visibleBuffer: tail).runTimerSeconds == nil)
    }

    @Test func tuiRunFinishedIsReported() {
        let tail = """
        ✓ All steps complete
        Run finished
        SWE-2.1 Max · bypass
        """
        #expect(DevinStatusLineParser.parse(visibleBuffer: tail).didReportCompletion)
    }
}
