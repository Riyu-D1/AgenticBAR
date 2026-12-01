import Foundation

public enum MarkAnimation: Equatable {
    case still
    case breathe
    case pulseAmber
    case checkFlourish
}

public enum PillAnimation: Equatable {
    case still
    case shimmer
}

public enum ApprovalAnimation: Equatable {
    case still
    case slideIn
}

public enum SessionTransitionAnimation: Equatable {
    case still
    case crossfade
}

public struct TouchBarAnimationPlan: Equatable {
    public var mark: MarkAnimation
    public var pill: PillAnimation
    public var approval: ApprovalAnimation
    public var sessionTransition: SessionTransitionAnimation

    public init(mark: MarkAnimation,
                pill: PillAnimation,
                approval: ApprovalAnimation,
                sessionTransition: SessionTransitionAnimation) {
        self.mark = mark
        self.pill = pill
        self.approval = approval
        self.sessionTransition = sessionTransition
    }

    public static let reducedMotion = TouchBarAnimationPlan(
        mark: .still,
        pill: .still,
        approval: .still,
        sessionTransition: .still
    )
}

/// Pure state-to-motion mapping. The views consume this plan, which keeps the
/// behavior testable without Touch Bar hardware or a running animation tree.
public enum TouchBarAnimationPlanner {
    public static func plan(for state: SessionState, reduceMotion: Bool) -> TouchBarAnimationPlan {
        guard !reduceMotion else { return .reducedMotion }

        switch state {
        case .working:
            return TouchBarAnimationPlan(
                mark: .breathe,
                pill: .shimmer,
                approval: .still,
                sessionTransition: .crossfade
            )
        case .waitingApproval:
            return TouchBarAnimationPlan(
                mark: .pulseAmber,
                pill: .still,
                approval: .slideIn,
                sessionTransition: .crossfade
            )
        case .done:
            return TouchBarAnimationPlan(
                mark: .checkFlourish,
                pill: .still,
                approval: .still,
                sessionTransition: .crossfade
            )
        case .idle:
            return TouchBarAnimationPlan(
                mark: .still,
                pill: .still,
                approval: .still,
                sessionTransition: .crossfade
            )
        }
    }

    public static func aggregateState(sessions: [AgentSession], approvalSession: AgentSession?) -> SessionState {
        if approvalSession != nil { return .waitingApproval }
        if sessions.contains(where: { $0.state == .working }) { return .working }
        if sessions.contains(where: { $0.state == .done }) { return .done }
        return .idle
    }
}

public enum TouchBarMotionTiming {
    public static let workingCycle: TimeInterval = 2.0
    public static let approvalCycle: TimeInterval = 1.5
    public static let doneCycle: TimeInterval = 2.0
    public static let entranceDuration: TimeInterval = 0.32
    public static let maximumFramesPerSecond: Float = 24
}
