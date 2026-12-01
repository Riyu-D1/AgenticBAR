import Foundation
import Testing
@testable import AgenticBARCore

struct TerminalSnapshotTests {
    @Test func decodesTerminalReaderJSONShape() throws {
        let json = #"""
        [
          {
            "id": 42,
            "title": "user — devin: Example task — node ◂ devin — 80×24",
            "tty": "/dev/ttys100",
            "busy": true,
            "contents": "❭ Ask Devin to build features"
          }
        ]
        """#

        let snapshots = try JSONDecoder().decode([TerminalWindowSnapshot].self, from: Data(json.utf8))
        #expect(snapshots.count == 1)
        #expect(snapshots[0].id == 42)
        #expect(snapshots[0].tty == "/dev/ttys100")
        #expect(snapshots[0].busy)
        #expect(
            DevinWindowTitleParser.taskName(fromWindowTitle: snapshots[0].title)
                == "Example task"
        )
    }
}
