import Foundation
import Testing
@testable import AgenticBARCore

struct GlobalHotKeyTests {
    @Test func defaultHotKeyIsControlOptionD() {
        #expect(GlobalHotKey.default.keyCode == 2)
        #expect(GlobalHotKey.default.modifiers == GlobalHotKey.controlModifier | GlobalHotKey.optionModifier)
        #expect(GlobalHotKey.default.canonicalString == "ctrl+opt+D")
    }

    @Test func parsesDefaultAndModifierAliases() {
        let parsed = GlobalHotKey.parse("control+option+d")
        #expect(parsed?.keyCode == 2)
        #expect(parsed?.modifiers == GlobalHotKey.controlModifier | GlobalHotKey.optionModifier)
        #expect(parsed?.canonicalString == "ctrl+opt+D")
    }

    @Test func parsesCustomHotKeys() {
        let space = GlobalHotKey.parse("cmd+shift+space")
        #expect(space?.keyCode == 49)
        #expect(space?.modifiers == GlobalHotKey.commandModifier | GlobalHotKey.shiftModifier)
        #expect(space?.canonicalString == "cmd+shift+space")

        let f5 = GlobalHotKey.parse("ctrl+F5")
        #expect(f5?.keyCode == 96)
        #expect(f5?.canonicalString == "ctrl+F5")
    }

    @Test func rejectsUnsafeOrUnknownHotKeys() {
        #expect(GlobalHotKey.parse("D") == nil)
        #expect(GlobalHotKey.parse("shift+D") == nil)
        #expect(GlobalHotKey.parse("ctrl+not-a-key") == nil)
        #expect(GlobalHotKey.parse("hyper+D") == nil)
    }
}
