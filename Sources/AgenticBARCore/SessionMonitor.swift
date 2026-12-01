import Foundation

/// Polls session sources on a serial background queue. Active sessions are
/// polled at the configured interval; idle periods back off to keep CPU low.
public final class SessionMonitor {
    public var onUpdate: (([AgentSession], [String]) -> Void)?

    private let sources: [SessionSource]
    private let pollIntervalSeconds: TimeInterval
    private let queue = DispatchQueue(label: "dev.agenticbar.session-monitor", qos: .utility)
    private var generation = 0

    public init(sources: [SessionSource], pollIntervalSeconds: TimeInterval) {
        self.sources = sources
        self.pollIntervalSeconds = max(1.0, pollIntervalSeconds)
    }

    public func start() {
        generation += 1
        schedulePoll(after: 0.1, generation: generation)
    }

    public func stop() {
        generation += 1
    }

    private func schedulePoll(after delay: TimeInterval, generation: Int) {
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == generation else { return }
            self.poll(generation: generation)
        }
    }

    private func poll(generation: Int) {
        var sessions: [AgentSession] = []
        var errors: [String] = []

        for source in sources {
            do {
                sessions.append(contentsOf: try source.fetchSessions())
            } catch {
                errors.append(String(describing: error))
            }
        }

        let nextInterval = sessions.isEmpty
            ? max(4.0, pollIntervalSeconds * 4)
            : pollIntervalSeconds

        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == generation else { return }
            self.onUpdate?(sessions, errors)
        }
        schedulePoll(after: nextInterval, generation: generation)
    }
}
