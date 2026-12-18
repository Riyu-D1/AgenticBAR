import Foundation
import Testing
@testable import AgenticBARCore

struct DevinTerminalSessionSourceTests {
    @Test func mapsOnlyTerminalWindowsWhoseTTYBelongsToAnInteractiveDevin() throws {
        let psOutput = """
         100 ttys101 devin            devin
         101 ttys101 devin            devin acp --process-model=in-process
        """
        let windowsJSON = #"""
        [
          {
            "id": 10,
            "title": "user — devin: Matching task — node ◂ devin — 80×24",
            "tty": "/dev/ttys101",
            "busy": true,
            "contents": "❭ Ask Devin to build features, fix bugs, or work on your code"
          },
          {
            "id": 11,
            "title": "user — devin: Stale task — node ◂ devin — 80×24",
            "tty": "/dev/ttys109",
            "busy": true,
            "contents": "❭ Ask Devin to build features, fix bugs, or work on your code"
          }
        ]
        """#

        let source = DevinTerminalSessionSource(
            processScanner: DevinProcessScanner { _, _, _, _ in psOutput },
            terminalReader: TerminalSnapshotReader { _, _, _, _ in windowsJSON }
        )

        let sessions = try source.fetchSessions()
        #expect(sessions.count == 1)
        #expect(sessions[0].windowID == 10)
        #expect(sessions[0].taskName == "Matching task")
        #expect(sessions[0].state == .idle)
    }


    @Test func processAgeIsNotMappedIntoSessionWorkingTime() throws {
        let psOutput = " 100 ttys101 12:34 devin            devin --model swe-2.1-max -- test"
        let windowsJSON = #"""
        [
          {
            "id": 10,
            "title": "user — devin: Matching task — node ◂ devin — 80×24",
            "tty": "/dev/ttys101",
            "busy": true,
            "contents": "esc twice to interrupt"
          }
        ]
        """#

        let source = DevinTerminalSessionSource(
            processScanner: DevinProcessScanner { _, _, _, _ in psOutput },
            terminalReader: TerminalSnapshotReader { _, _, _, _ in windowsJSON }
        )

        let session = try source.fetchSessions().first
        // ps etime is process existence, not work. The source must leave
        // working time unset; argv --model remains only a fallback.
        #expect(session?.elapsedSeconds == nil)
        #expect(session?.modelName == "swe-2.1-max")
        #expect(session?.processKey == DevinProcessScanner.processKey(pid: 100, tty: "/dev/ttys101"))
    }

    @Test func statusLineFactsOverrideArgvFallback() throws {
        let psOutput = " 100 ttys101 12:34 devin            devin --model swe-2.1-max -- test"
        let windowsJSON = #"""
        [
          {
            "id": 10,
            "title": "user — devin: Matching task — node ◂ devin — 80×24",
            "tty": "/dev/ttys101",
            "busy": true,
            "contents": "SWE-2.1 Max · bypass\nContext: 174k / 262k tokens (66%)"
          }
        ]
        """#

        let source = DevinTerminalSessionSource(
            processScanner: DevinProcessScanner { _, _, _, _ in psOutput },
            terminalReader: TerminalSnapshotReader { _, _, _, _ in windowsJSON }
        )

        let session = try source.fetchSessions().first
        #expect(session?.modelName == "SWE-2.1 Max")
        #expect(session?.permissionMode == "bypass")
        #expect(session?.contextTokensUsed == 174_000)
        #expect(session?.contextTokenLimit == 262_000)
        #expect(session?.contextUsagePercent == 66)
    }

    @Test func fallsBackToWindowTitlesWhenInteractiveDevinHasNoTTY() throws {
        let psOutput = " 100 ?? devin            devin -- test"
        let windowsJSON = #"""
        [
          {
            "id": 10,
            "title": "user — devin: Detached task — node ◂ devin — 80×24",
            "tty": "/dev/ttys101",
            "busy": true,
            "contents": "❭ Ask Devin to build features, fix bugs, or work on your code"
          }
        ]
        """#

        let source = DevinTerminalSessionSource(
            processScanner: DevinProcessScanner { _, _, _, _ in psOutput },
            terminalReader: TerminalSnapshotReader { _, _, _, _ in windowsJSON }
        )

        #expect(try source.fetchSessions().count == 1)
    }
}
