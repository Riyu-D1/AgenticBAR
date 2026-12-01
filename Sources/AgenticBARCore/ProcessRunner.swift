import Foundation

public enum ProcessRunnerError: Error, Equatable, CustomStringConvertible {
    case timedOut
    case nonZeroExit(status: Int32, stderr: String)

    public var description: String {
        switch self {
        case .timedOut:
            return "process timed out"
        case let .nonZeroExit(status, stderr):
            let trimmed = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "process exited with status \(status)" : trimmed
        }
    }
}

private final class LockedData {
    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}

public struct ProcessRunner {
    public init() {}

    public func run(executable: String,
                    arguments: [String] = [],
                    input: String? = nil,
                    timeout: TimeInterval = 5) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        let stdinPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.standardInput = stdinPipe

        let stdoutData = LockedData()
        let stderrData = LockedData()
        let ioGroup = DispatchGroup()
        let ioQueue = DispatchQueue(label: "dev.agenticbar.process-io", attributes: .concurrent)

        ioGroup.enter()
        ioQueue.async {
            stdoutData.append(stdoutPipe.fileHandleForReading.readDataToEndOfFile())
            ioGroup.leave()
        }
        ioGroup.enter()
        ioQueue.async {
            stderrData.append(stderrPipe.fileHandleForReading.readDataToEndOfFile())
            ioGroup.leave()
        }

        let waitGroup = DispatchGroup()
        waitGroup.enter()
        process.terminationHandler = { _ in waitGroup.leave() }

        try process.run()
        if let input {
            stdinPipe.fileHandleForWriting.write(Data(input.utf8))
        }
        stdinPipe.fileHandleForWriting.closeFile()

        if waitGroup.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            _ = waitGroup.wait(timeout: .now() + 1)
            _ = ioGroup.wait(timeout: .now() + 1)
            throw ProcessRunnerError.timedOut
        }
        _ = ioGroup.wait(timeout: .now() + 1)

        let stderr = String(data: stderrData.snapshot(), encoding: .utf8) ?? ""
        guard process.terminationStatus == 0 else {
            throw ProcessRunnerError.nonZeroExit(status: process.terminationStatus, stderr: stderr)
        }
        return String(data: stdoutData.snapshot(), encoding: .utf8) ?? ""
    }
}
