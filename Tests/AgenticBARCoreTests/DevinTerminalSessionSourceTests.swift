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
