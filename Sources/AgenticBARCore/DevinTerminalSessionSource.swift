import Foundation

public final class DevinTerminalSessionSource: SessionSource {
    public let sourceName = "devin-terminal"

    private let processScanner: DevinProcessScanner
    private let terminalReader: TerminalSnapshotReader
    private let terminalInteractor: TerminalInteractor
    private var automationRetryAfter = Date.distantPast
    private var lastAutomationError: Error?
    public private(set) var lastScanHadInteractiveProcess = false
    public private(set) var lastInteractiveProcessKeys: Set<String>? = nil

    public init(processScanner: DevinProcessScanner = DevinProcessScanner(),
                terminalReader: TerminalSnapshotReader = TerminalSnapshotReader(),
                terminalInteractor: TerminalInteractor = TerminalInteractor()) {
        self.processScanner = processScanner
        self.terminalReader = terminalReader
        self.terminalInteractor = terminalInteractor
    }

    public func fetchSessions() throws -> [AgentSession] {
        let processScan = processScanner.scan()
        lastScanHadInteractiveProcess = processScan.hasInteractiveDevinProcess
        lastInteractiveProcessKeys = processScan.interactiveProcessKeys
        guard processScan.hasInteractiveDevinProcess else { return [] }

        // A first-run Automation prompt can make osascript hang until a human
        // answers it. After a failure, back off briefly rather than spawning a
        // new osascript on every poll.
        if Date() < automationRetryAfter {
            if let lastAutomationError { throw lastAutomationError }
            return []
        }

        let windows: [TerminalWindowSnapshot]
        do {
            windows = try terminalReader.read()
            lastAutomationError = nil
        } catch {
            lastAutomationError = error
            automationRetryAfter = Date().addingTimeInterval(10)
            throw error
        }

        return windows.compactMap { window in
            guard window.busy,
                  matchesInteractiveTTY(window.tty, interactiveTTYs: processScan.interactiveTTYs),
                  let taskName = DevinWindowTitleParser.taskName(fromWindowTitle: window.title) else {
                return nil
            }
            let metadata = window.tty.flatMap { processScan.metadataByTTY[$0] }
            let status = DevinStatusLineParser.parse(visibleBuffer: window.contents)
            let processKey = metadata?.pid.flatMap { pid in
                window.tty.map { DevinProcessScanner.processKey(pid: pid, tty: $0) }
            }
            return AgentSession(
                id: "\(sourceName)-window-\(window.id)",
                sourceName: sourceName,
                taskName: taskName,
                state: DevinStateParser.parse(visibleBuffer: window.contents),
                windowID: window.id,
                tty: window.tty,
                elapsedSeconds: nil,
                processKey: processKey,
                tuiTimerSeconds: status.runTimerSeconds,
                modelName: status.modelName ?? metadata?.modelName,
                permissionMode: status.permissionMode,
                contextTokensUsed: status.contextTokensUsed,
                contextTokenLimit: status.contextTokenLimit,
                contextUsagePercent: status.contextUsagePercent,
                didReportCompletion: status.didReportCompletion,
                lastActivity: DevinStateParser.lastActivity(visibleBuffer: window.contents)
            )
        }
    }

    private func matchesInteractiveTTY(_ windowTTY: String?, interactiveTTYs: Set<String>) -> Bool {
        guard !interactiveTTYs.isEmpty else {
            // Detached Devin processes do not expose a tty in ps. In that
            // case fall back to the window title rather than hiding sessions.
            return true
        }
        guard let windowTTY else { return false }
        return interactiveTTYs.contains(windowTTY)
    }

    public func activate(session: AgentSession) throws {
        try terminalInteractor.activate(windowID: session.windowID, tty: session.tty)
    }

    public func sendApproval(_ action: ApprovalAction, to session: AgentSession) throws {
        try terminalInteractor.sendApproval(action, windowID: session.windowID, tty: session.tty)
    }
}
