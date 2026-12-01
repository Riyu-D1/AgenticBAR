import Foundation

public struct TerminalWindowSnapshot: Codable, Equatable {
    public let id: Int
    public let title: String
    public let tty: String?
    public let busy: Bool
    public let contents: String

    public init(id: Int, title: String, tty: String?, busy: Bool, contents: String) {
        self.id = id
        self.title = title
        self.tty = tty
        self.busy = busy
        self.contents = contents
    }
}

public struct TerminalSnapshotReader {
    public typealias Runner = (String, [String], String?, TimeInterval) throws -> String

    private let run: Runner

    public init(run: @escaping Runner = { executable, arguments, input, timeout in
        try ProcessRunner().run(executable: executable, arguments: arguments, input: input, timeout: timeout)
    }) {
        self.run = run
    }

    public func read() throws -> [TerminalWindowSnapshot] {
        let output = try run("/usr/bin/osascript", ["-l", "JavaScript"], Self.script, 3)
        guard let data = output.data(using: .utf8) else { return [] }
        return try JSONDecoder().decode([TerminalWindowSnapshot].self, from: data)
    }

    // Only the selected tab is read, matching Terminal's AppleScript model and
    // keeping the capture to what is visible on screen.
    static let script = #"""
var terminal = Application('Terminal');
var snapshots = [];
if (terminal.running()) {
  var windows = terminal.windows();
  for (var i = 0; i < windows.length; i++) {
    try {
      var window = windows[i];
      var tabs = window.tabs();
      var selected = null;
      for (var j = 0; j < tabs.length; j++) {
        if (tabs[j].selected()) {
          selected = tabs[j];
          break;
        }
      }
      if (selected !== null) {
        var contents = String(selected.contents());
        if (contents.length > 6000) {
          contents = contents.substring(contents.length - 6000);
        }
        snapshots.push({
          id: window.id(),
          title: String(window.name()),
          tty: String(selected.tty()),
          busy: Boolean(selected.busy()),
          contents: contents
        });
      }
    } catch (windowError) {
    }
  }
}
JSON.stringify(snapshots);
"""#
}
