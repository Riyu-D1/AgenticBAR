import Testing
@testable import AgenticBARCore

struct DevinWindowTitleParserTests {
    @Test func extractsTaskFromTerminalTitleShape() {
        let title = "user — devin: Build a Touch Bar companion — node ◂ devin -- 80×24"
        #expect(
            DevinWindowTitleParser.taskName(fromWindowTitle: title)
                == "Build a Touch Bar companion"
        )
    }

    @Test func extractsTruncatedTaskBeforeTerminalMetadata() {
        let title = "user — devin: Follow the setup instructions until all ga — node ◂ devin — 80×24"
        #expect(
            DevinWindowTitleParser.taskName(fromWindowTitle: title)
                == "Follow the setup instructions until all ga"
        )
    }

    @Test func returnsNilWithoutDevinMarker() {
        #expect(DevinWindowTitleParser.taskName(fromWindowTitle: "user — zsh — 80×24") == nil)
    }

    @Test func returnsNilForEmptyTaskName() {
        #expect(DevinWindowTitleParser.taskName(fromWindowTitle: "user — devin: — node ◂ devin — 80×24") == nil)
    }

    @Test func shortensTaskNames() {
        #expect(
            DevinWindowTitleParser.shortenedTaskName("abcdefghijklmnopqrstuvwxyz", maximumCharacters: 10)
                == "abcdefghi…"
        )
        #expect(
            DevinWindowTitleParser.shortenedTaskName("short", maximumCharacters: 10)
                == "short"
        )
    }
}
