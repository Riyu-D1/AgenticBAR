import Foundation

/// A configurable global keyboard shortcut. `modifiers` uses Carbon's
/// RegisterEventHotKey mask so the controller does not need Accessibility or
/// Input Monitoring permission merely to open the Touch Bar sessions view.
public struct GlobalHotKey: Equatable {
    public static let controlModifier: UInt32 = 0x1000
    public static let optionModifier: UInt32 = 0x0800
    public static let commandModifier: UInt32 = 0x0100
    public static let shiftModifier: UInt32 = 0x0200

    public let keyCode: UInt32
    public let modifiers: UInt32
    public let canonicalString: String

    public init(keyCode: UInt32, modifiers: UInt32, canonicalString: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.canonicalString = canonicalString
    }

    public static let `default` = GlobalHotKey(
        keyCode: 2, // kVK_ANSI_D
        modifiers: controlModifier | optionModifier,
        canonicalString: "ctrl+opt+D"
    )

    /// Parses shortcuts such as `ctrl+opt+D`, `control+option+d`, or
    /// `cmd+shift+space`. At least one non-shift modifier is required so a
    /// plain typing key cannot become a global interception.
    public static func parse(_ value: String) -> GlobalHotKey? {
        let tokens = value
            .split(separator: "+", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty }
        guard tokens.count >= 2, let keyToken = tokens.last else { return nil }

        var modifiers: UInt32 = 0
        var modifierNames: [String] = []
        for token in tokens.dropLast() {
            switch token {
            case "ctrl", "control":
                modifiers |= controlModifier
                modifierNames.append("ctrl")
            case "opt", "option", "alt":
                modifiers |= optionModifier
                modifierNames.append("opt")
            case "cmd", "command":
                modifiers |= commandModifier
                modifierNames.append("cmd")
            case "shift":
                modifiers |= shiftModifier
                modifierNames.append("shift")
            default:
                return nil
            }
        }
        guard modifiers & (controlModifier | optionModifier | commandModifier) != 0 else { return nil }
        guard let key = keyCodeAndDisplayName(for: keyToken) else { return nil }

        return GlobalHotKey(
            keyCode: key.code,
            modifiers: modifiers,
            canonicalString: (modifierNames + [key.displayName]).joined(separator: "+")
        )
    }

    private static func keyCodeAndDisplayName(for token: String) -> (code: UInt32, displayName: String)? {
        if token.count == 1, let character = token.uppercased().first,
           let code = ansiKeyCodes[character] {
            return (code, String(character))
        }

        switch token {
        case "space": return (49, "space")
        case "return", "enter": return (36, "return")
        case "tab": return (48, "tab")
        case "escape", "esc": return (53, "escape")
        case "delete", "backspace": return (51, "delete")
        case "left": return (123, "left")
        case "right": return (124, "right")
        case "down": return (125, "down")
        case "up": return (126, "up")
        default:
            if token.count >= 2, token.first == "f", let number = UInt32(token.dropFirst()), (1...12).contains(number) {
                return (functionKeyCodes[number] ?? 0, "F\(number)")
            }
            return nil
        }
    }

    private static let ansiKeyCodes: [Character: UInt32] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7,
        "C": 8, "V": 9, "B": 11, "Q": 12, "W": 13, "E": 14, "R": 15,
        "Y": 16, "T": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22,
        "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "O": 31, "U": 32,
        "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46
    ]

    private static let functionKeyCodes: [UInt32: UInt32] = [
        1: 122, 2: 120, 3: 99, 4: 118, 5: 96, 6: 97,
        7: 98, 8: 100, 9: 101, 10: 109, 11: 103, 12: 111
    ]
}
