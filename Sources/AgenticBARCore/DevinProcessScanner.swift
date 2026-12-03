import Foundation

public struct DevinProcessMetadata: Equatable {
    public let pid: Int?
    public let modelName: String?

    public init(pid: Int? = nil, modelName: String? = nil) {
        self.pid = pid
        self.modelName = modelName
    }
}

public struct DevinProcessScan: Equatable {
    public let interactiveCount: Int
    public let interactiveTTYs: Set<String>
    public let metadataByTTY: [String: DevinProcessMetadata]
    public let interactiveProcessKeys: Set<String>

    public init(interactiveCount: Int,
                interactiveTTYs: Set<String>,
                metadataByTTY: [String: DevinProcessMetadata] = [:]) {
        self.interactiveCount = interactiveCount
        self.interactiveTTYs = interactiveTTYs
        self.metadataByTTY = metadataByTTY
        self.interactiveProcessKeys = Set(metadataByTTY.compactMap { tty, metadata in
            metadata.pid.map { DevinProcessScanner.processKey(pid: $0, tty: tty) }
        })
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
            ["-axo", "pid=,tty=,etime=,ucomm=,args="],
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
        var metadataByTTY: [String: DevinProcessMetadata] = [:]

        for rawLine in psOutput.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let parts = line.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true)

            let tty: String
            let commandName: String
            let args: String

            guard parts.count >= 4 else { continue }
            tty = String(parts[1])

            if parseElapsedSeconds(String(parts[2])) != nil {
                // pid tty etime ucomm args (the shape requested by scan()).
                guard parts.count == 5 else { continue }
                commandName = String(parts[3])
                args = String(parts[4])
            } else {
                // pid tty ucomm args. Accepting the older shape keeps the parser
                // forgiving when tests or a downstream caller fixture predate etime.
                // Swift's maxSplits is a split count, so an old-shape args string
                // with spaces may occupy both parts[3] and parts[4].
                commandName = String(parts[2])
                args = parts.count == 5
                    ? String(parts[3]) + " " + String(parts[4])
                    : String(parts[3])
            }

            guard commandName == "devin", isInteractiveDevinCommand(args) else { continue }
            count += 1

            guard tty != "??" else { continue }
            let deviceTTY = "/dev/" + tty
            ttys.insert(deviceTTY)
            metadataByTTY[deviceTTY] = DevinProcessMetadata(
                pid: Int(parts[0]),
                modelName: parseModelName(fromArguments: args)
            )
        }

        return DevinProcessScan(
            interactiveCount: count,
            interactiveTTYs: ttys,
            metadataByTTY: metadataByTTY
        )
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

    public static func processKey(pid: Int, tty: String) -> String {
        "pid\(pid)\(tty.replacingOccurrences(of: "/dev/", with: "@"))"
    }

    public static func parseModelName(fromArguments args: String) -> String? {
        let tokens = args.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        for (index, token) in tokens.enumerated() {
            if token == "--" { break }
            if token == "--model", index + 1 < tokens.count {
                let value = tokens[index + 1]
                if !value.hasPrefix("-") { return value }
            }
            if token.hasPrefix("--model=") {
                let value = String(token.dropFirst("--model=".count))
                return value.isEmpty ? nil : value
            }
        }
        return nil
    }

    /// Parses ps(1)'s etime shape: [[dd-]hh:]mm:ss.
    public static func parseElapsedSeconds(_ value: String) -> TimeInterval? {
        var remaining = value.trimmingCharacters(in: .whitespaces)
        var days = 0
        let daySplit = remaining.split(separator: "-", maxSplits: 1).map(String.init)
        if daySplit.count == 2, let parsedDays = Int(daySplit[0]) {
            days = parsedDays
            remaining = daySplit[1]
        }

        let components = remaining.split(separator: ":").compactMap { Int($0) }
        let hours: Int
        let minutes: Int
        let seconds: Int
        switch components.count {
        case 2:
            hours = 0
            minutes = components[0]
            seconds = components[1]
        case 3:
            hours = components[0]
            minutes = components[1]
            seconds = components[2]
        default:
            return nil
        }
        guard minutes >= 0, seconds >= 0, hours >= 0, days >= 0 else { return nil }
        return TimeInterval(((days * 24 + hours) * 60 + minutes) * 60 + seconds)
    }
}
