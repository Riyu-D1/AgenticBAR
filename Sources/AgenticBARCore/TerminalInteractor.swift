import Foundation

public struct TerminalInteractor {
    public typealias Runner = (String, [String], String?, TimeInterval) throws -> String

    private let run: Runner

    public init(run: @escaping Runner = { executable, arguments, input, timeout in
        try ProcessRunner().run(executable: executable, arguments: arguments, input: input, timeout: timeout)
    }) {
        self.run = run
    }

    public func activate(windowID: Int, tty: String? = nil) throws {
        var selectTabLines = ""
        if let tty {
            selectTabLines = """

              set targetTTY to "\(Self.appleScriptEscaped(tty))"
              repeat with candidateTab in tabs of window id \(windowID)
                if tty of candidateTab is targetTTY then
                  set selected of candidateTab to true
                end if
              end repeat
            """
        }

        let script = """
        tell application "Terminal"
          activate
          set index of window id \(windowID) to 1\(selectTabLines)
        end tell
        """
        _ = try run("/usr/bin/osascript", [], script, 2)
        // Keyboard input is focus-based. Give WindowServer a short beat to
        // finish raising the selected Terminal window before posting the key.
        Thread.sleep(forTimeInterval: 0.15)
    }

    public func sendApproval(_ action: ApprovalAction, windowID: Int, tty: String? = nil) throws {
        try activate(windowID: windowID, tty: tty)
        switch action {
        case .allowOnce:
            KeySender.type("1")
        case .alwaysAllow:
            KeySender.type("4")
        case .reject:
            KeySender.tap(KeySender.escape)
        }
    }

    private static func appleScriptEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
