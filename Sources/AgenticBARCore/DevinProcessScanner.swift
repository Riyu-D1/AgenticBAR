import Foundation

public struct DevinProcessScan: Equatable {
    public let interactiveCount: Int
    public let interactiveTTYs: Set<String>

    public init(interactiveCount: Int, interactiveTTYs: Set<String>) {
        self.interactiveCount = interactiveCount
        self.interactiveTTYs = interactiveTTYs
    }

    public var hasInteractiveDevinProcess: Bool {
        interactiveCount > 0
    }
}

public struct DevinProcessScanner {
    public typealias Runner = (String, [String], String?, TimeInterval) throws -> String

    private let run: Runner

    public init(run: @escaping Runner = { executable, arguments, input, timeout in
        try ProcessRunner().run(executable: executable, arguments: arguments, input: input, timeout: timeout)
    }) {
        self.run = run
    }

    public func scan() -> DevinProcessScan {
        guard let output = try? run(
            "/bin/ps",
            ["-axo", "pid=,tty=,ucomm=,args="],
            nil,
            2
        ) else {
            return DevinProcessScan(interactiveCount: 0, interactiveTTYs: [])
        }
        return Self.parse(psOutput: output)
    }

    public static func parse(psOutput: String) -> DevinProcessScan {
        var count = 0
        var ttys = Set<String>()

        for rawLine in psOutput.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4, parts[2] == "devin" else { continue }

            let args = String(parts[3])
            guard isInteractiveDevinCommand(args) else { continue }
            count += 1

            let tty = String(parts[1])
            if tty != "??" {
                ttys.insert("/dev/" + tty)
            }
        }

        return DevinProcessScan(interactiveCount: count, interactiveTTYs: ttys)
    }

    public static func isInteractiveDevinCommand(_ args: String) -> Bool {
        let tokens = args.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard let executable = tokens.first,
              URL(fileURLWithPath: executable).lastPathComponent == "devin" else {
            return false
        }
        guard tokens.count > 1 else { return true }

        let second = tokens[1]
        guard second.hasPrefix("-") else { return false }

        // `devin -p/--print` is a one-shot command, not a terminal session UI.
        for token in tokens.dropFirst() {
            if token == "--" { break }
            if token == "-p" || token == "--print" { return false }
        }
        return true
    }
}
