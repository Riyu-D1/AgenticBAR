import Foundation

public enum ExpandedNavigationPage: Equatable {
    case list
    case detail(sessionID: String)
}

/// Pure expand/collapse and list/detail behavior for the system-modal bar.
/// The AppKit owner uses this state machine; tests exercise it without
/// private Touch Bar APIs.
public struct TouchBarExpansionStateMachine: Equatable {
    public private(set) var isExpanded = false
    public private(set) var closesAt: Date?
    public private(set) var page: ExpandedNavigationPage = .list
    private var timeout: TimeInterval = SessionTiming.expandedAutoCloseDelay

    public init() {}

    public mutating func expand(now: Date, timeout: TimeInterval) {
        self.timeout = timeout
        isExpanded = true
        page = .list
        closesAt = now.addingTimeInterval(timeout)
    }

    public mutating func collapse() {
        isExpanded = false
        closesAt = nil
        page = .list
    }

    /// A terminal activation or approval is a completed gesture, so the modal
    /// still closes immediately after it.
    public mutating func userActed() {
        collapse()
    }

    /// Navigation is interaction rather than completion: it only resets the
    /// idle deadline.
    public mutating func noteInteraction(now: Date) {
        guard isExpanded else { return }
        closesAt = now.addingTimeInterval(timeout)
    }

    public mutating func drillIntoSession(_ sessionID: String, now: Date) {
        guard isExpanded else { return }
        page = .detail(sessionID: sessionID)
        noteInteraction(now: now)
    }

    public mutating func backToList(now: Date) {
        guard isExpanded else { return }
        page = .list
        noteInteraction(now: now)
    }

    @discardableResult
    public mutating func handleTimeout(now: Date, isPaused: Bool = false) -> Bool {
        guard !isPaused else { return false }
        guard isExpanded, let closesAt, now >= closesAt else { return false }
        collapse()
        return true
    }

    public mutating func sessionsBecameEmpty() {
        collapse()
    }
}
