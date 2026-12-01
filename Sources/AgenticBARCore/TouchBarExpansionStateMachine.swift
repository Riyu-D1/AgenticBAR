import Foundation

/// Pure expand/collapse behavior for the system-modal bar. The AppKit owner
/// uses this state machine; tests exercise it without private Touch Bar APIs.
public struct TouchBarExpansionStateMachine: Equatable {
    public private(set) var isExpanded = false
    public private(set) var closesAt: Date?

    public init() {}

    public mutating func expand(now: Date, timeout: TimeInterval) {
        isExpanded = true
        closesAt = now.addingTimeInterval(timeout)
    }

    public mutating func collapse() {
        isExpanded = false
        closesAt = nil
    }

    public mutating func userActed() {
        collapse()
    }

    @discardableResult
    public mutating func handleTimeout(now: Date) -> Bool {
        guard isExpanded, let closesAt, now >= closesAt else { return false }
        collapse()
        return true
    }

    public mutating func sessionsBecameEmpty() {
        collapse()
    }
}
