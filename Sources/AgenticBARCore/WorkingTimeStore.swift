import Foundation

/// Persists truthful active-time clocks using only opaque process keys and
/// numeric second counts. No task names, tty buffer contents, or paths are stored.
public final class WorkingTimeStore {
    public static var defaultFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".agenticbar", isDirectory: true)
            .appendingPathComponent("working-times.json")
    }

    public let fileURL: URL

    public init(fileURL: URL = WorkingTimeStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    public func load() -> [String: TimeInterval] {
        guard let data = try? Data(contentsOf: fileURL),
              let values = try? JSONDecoder().decode([String: TimeInterval].self, from: data) else {
            return [:]
        }
        return values.filter { $0.value.isFinite && $0.value >= 0 }
    }

    public func save(_ values: [String: TimeInterval]) {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(values).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("AgenticBAR: could not persist working-time statistics")
        }
    }
}

public struct SessionRuntimeUpdate: Equatable {
    public let sessions: [AgentSession]
    public let newCompletions: [SessionCompletion]
    public let clockValues: [String: TimeInterval]
}

/// Pure active-time and process-completion accounting. The clock is keyed by
/// pid+tty, never by task name, and advances only in working/approval states.
public struct SessionRuntimeTracker {
    private struct Clock: Equatable {
        var accumulatedSeconds: TimeInterval
        var lastUpdate: Date
        var wasActive: Bool
        var hasWorked: Bool
    }

    private var clocks: [String: Clock] = [:]
    private var completedProcessKeys: Set<String>

    public init(savedClocks: [String: TimeInterval] = [:], completedProcessKeys: Set<String> = [], now: Date = Date()) {
        for (key, seconds) in savedClocks {
            clocks[key] = Clock(
                accumulatedSeconds: seconds,
                lastUpdate: now,
                wasActive: false,
                hasWorked: seconds > 0
            )
        }
        self.completedProcessKeys = completedProcessKeys
    }

    public mutating func update(sessions: [AgentSession],
                                liveProcessKeys: Set<String>?,
                                now: Date) -> SessionRuntimeUpdate {
        var transformed: [AgentSession] = []
        var completions: [SessionCompletion] = []
        var keysSeenThisUpdate = Set<String>()

        for session in sessions {
            var activeSeconds: TimeInterval?
            var source = session.timeSource
            if let key = session.processKey {
                keysSeenThisUpdate.insert(key)
                var clock = clocks[key] ?? Clock(accumulatedSeconds: 0, lastUpdate: now, wasActive: false, hasWorked: false)
                let active = isActive(session.state)

                // Devin's spinner timer measures the current turn. When a
                // process is first seen mid-turn it is the only truthful
                // evidence of work that predates AgenticBAR, so it seeds the
                // clock once; afterwards the clock accumulates poll to poll.
                // Using the timer forever would be wrong because it resets
                // every turn and would erase earlier working time.
                var seededFromTui = false
                if clock.accumulatedSeconds == 0, !clock.hasWorked,
                   active, let tuiSeconds = session.tuiTimerSeconds, tuiSeconds > 0 {
                    clock.accumulatedSeconds = tuiSeconds
                    seededFromTui = true
                }

                if active, clock.wasActive {
                    clock.accumulatedSeconds += max(0, now.timeIntervalSince(clock.lastUpdate))
                }
                clock.hasWorked = clock.hasWorked || active || clock.accumulatedSeconds > 0
                clock.wasActive = active
                clock.lastUpdate = now
                clocks[key] = clock
                activeSeconds = clock.accumulatedSeconds
                source = seededFromTui ? .tuiTimer : .workingClock
            } else {
                // There is no trustworthy key for a clock. Do not substitute
                // process wall-clock age and present it as work time.
                activeSeconds = nil
                source = .etimeFallback
            }

            transformed.append(session.replacingRuntime(
                elapsedSeconds: activeSeconds,
                timeSource: source
            ))

            if session.didReportCompletion,
               let key = session.processKey,
               !completedProcessKeys.contains(key) {
                completedProcessKeys.insert(key)
                completions.append(SessionCompletion(sessionID: key, finishedAt: now))
            }
        }

        if let liveProcessKeys {
            for (key, clock) in clocks where clock.hasWorked
                && !keysSeenThisUpdate.contains(key)
                && !liveProcessKeys.contains(key)
                && !completedProcessKeys.contains(key) {
                completedProcessKeys.insert(key)
                completions.append(SessionCompletion(sessionID: key, finishedAt: now))
            }
            // Forget clocks long after process exit so pid reuse cannot carry
            // an old session's time into a new interactive Devin process.
            let liveOrVisible = liveProcessKeys.union(keysSeenThisUpdate)
            clocks = clocks.filter { key, _ in liveOrVisible.contains(key) }
        }

        return SessionRuntimeUpdate(
            sessions: transformed,
            newCompletions: completions,
            clockValues: clocks.mapValues(\.accumulatedSeconds)
        )
    }

    private func isActive(_ state: SessionState) -> Bool {
        state == .working || state == .waitingApproval
    }
}

public extension AgentSession {
    func replacingRuntime(elapsedSeconds: TimeInterval?,
                          timeSource: SessionTimeSource) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: sourceName,
            taskName: taskName,
            state: state,
            windowID: windowID,
            tty: tty,
            elapsedSeconds: elapsedSeconds,
            timeSource: timeSource,
            processKey: processKey,
            tuiTimerSeconds: tuiTimerSeconds,
            modelName: modelName,
            permissionMode: permissionMode,
            contextTokensUsed: contextTokensUsed,
            contextTokenLimit: contextTokenLimit,
            contextUsagePercent: contextUsagePercent,
            didReportCompletion: didReportCompletion,
            lastActivity: lastActivity
        )
    }
}
