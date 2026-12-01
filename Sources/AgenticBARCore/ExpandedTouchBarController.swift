import AppKit

public struct ExpandedTouchBarInput: Equatable {
    public var sessions: [AgentSession]
    public var selectedSessionID: String?
    public var approvalSession: AgentSession?

    public init(sessions: [AgentSession],
                selectedSessionID: String?,
                approvalSession: AgentSession?) {
        self.sessions = sessions
        self.selectedSessionID = selectedSessionID
        self.approvalSession = approvalSession
    }
}

/// Owns the temporary expanded system-modal bar. macOS supplies the native
/// close control because presentation is tied to the tray item identifier.
public final class ExpandedTouchBarController: NSObject, NSTouchBarDelegate {
    public var onSessionSelected: ((String) -> Void)?
    public var onApproval: ((ApprovalAction) -> Void)?
    public var onDidClose: (() -> Void)?

    private var input = ExpandedTouchBarInput(sessions: [], selectedSessionID: nil, approvalSession: nil)
    private var machine = TouchBarExpansionStateMachine()
    private var touchBar: NSTouchBar?
    private var sessionControl: NSSegmentedControl?
    private var statsLabel: NSTextField?
    private var autoCloseTimer: Timer?
    private var visibilityObservation: NSKeyValueObservation?
    private var structuralFingerprint = StructuralFingerprint(sessionIDs: [], showsApproval: false)

    public var isExpanded: Bool {
        machine.isExpanded
    }

    public override init() {
        super.init()
    }

    public func update(_ input: ExpandedTouchBarInput) {
        self.input = input

        guard machine.isExpanded else { return }
        if input.sessions.isEmpty {
            machine.sessionsBecameEmpty()
            dismissPresentedBar()
            return
        }

        let fingerprint = StructuralFingerprint(input: input)
        if fingerprint != structuralFingerprint {
            presentExpandedBar()
        } else {
            refreshDynamicControls()
        }
    }

    public func expand() {
        guard !input.sessions.isEmpty else { return }
        machine.expand(now: Date(), timeout: SessionTiming.expandedAutoCloseDelay)
        presentExpandedBar()
        scheduleAutoCloseTimer()
    }

    public func collapse() {
        machine.collapse()
        dismissPresentedBar()
    }

    private func presentExpandedBar() {
        let bar = NSTouchBar()
        bar.delegate = self
        var identifiers: [NSTouchBarItem.Identifier] = [.sessions, .stats, .flexibleSpace]
        if input.approvalSession != nil {
            identifiers += [.approvalAllow, .approvalAlways, .approvalReject]
        }
        bar.defaultItemIdentifiers = identifiers

        structuralFingerprint = StructuralFingerprint(input: input)
        sessionControl = nil
        statsLabel = nil

        visibilityObservation?.invalidate()
        visibilityObservation = nil
        if let oldBar = touchBar, oldBar !== bar {
            SystemModalTouchBar.dismiss(oldBar)
        }
        touchBar = bar
        visibilityObservation = bar.observe(\.isVisible, options: [.new]) { [weak self, weak bar] _, _ in
            DispatchQueue.main.async {
                guard let self, let bar, self.touchBar === bar else { return }
                if !bar.isVisible {
                    self.systemModalWasClosedExternally()
                }
            }
        }
        SystemModalTouchBar.present(bar, placement: 1)
        refreshDynamicControls()
    }

    private func dismissPresentedBar() {
        let wasPresented = touchBar != nil
        autoCloseTimer?.invalidate()
        autoCloseTimer = nil
        visibilityObservation?.invalidate()
        visibilityObservation = nil
        if let touchBar {
            SystemModalTouchBar.dismiss(touchBar)
        }
        touchBar = nil
        sessionControl = nil
        statsLabel = nil
        if wasPresented {
            onDidClose?()
        }
    }

    /// The native close box is owned by macOS, so it does not call any app
    /// action. NSTouchBar.isVisible is KVO-observable and is the public signal
    /// that the system modal has gone away; use it to reset our state machine
    /// and re-assert the tray item instead of leaving the controller expanded
    /// forever.
    private func systemModalWasClosedExternally() {
        machine.collapse()
        autoCloseTimer?.invalidate()
        autoCloseTimer = nil
        visibilityObservation?.invalidate()
        visibilityObservation = nil
        touchBar = nil
        sessionControl = nil
        statsLabel = nil
        onDidClose?()
    }

    private func scheduleAutoCloseTimer() {
        autoCloseTimer?.invalidate()
        autoCloseTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.machine.handleTimeout(now: Date()) {
                self.dismissPresentedBar()
            }
        }
    }

    private func refreshDynamicControls() {
        guard let sessionControl else { return }
        for (index, session) in input.sessions.enumerated() where index < sessionControl.segmentCount {
            sessionControl.setLabel(TouchBarAppearancePlanner.segmentTitle(for: session), forSegment: index)
        }
        if let selectedIndex = input.sessions.firstIndex(where: { $0.id == input.selectedSessionID }) {
            sessionControl.selectedSegment = selectedIndex
        }

        let selectedSession = input.sessions.first { $0.id == input.selectedSessionID } ?? input.sessions.first
        statsLabel?.stringValue = TouchBarAppearancePlanner.statsText(
            sessions: input.sessions,
            selectedSession: selectedSession
        )
    }

    public func touchBar(_ touchBar: NSTouchBar,
                         makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case .sessions:
            let control = ExpandedControlFactory.makeSessionControl(
                sessions: input.sessions,
                selectedSessionID: input.selectedSessionID,
                target: self,
                action: #selector(sessionSegmentSelected(_:))
            )
            sessionControl = control
            return item(identifier, view: control)

        case .stats:
            let selectedSession = input.sessions.first { $0.id == input.selectedSessionID } ?? input.sessions.first
            let label = ExpandedControlFactory.makeStatsLabel(
                text: TouchBarAppearancePlanner.statsText(sessions: input.sessions, selectedSession: selectedSession)
            )
            statsLabel = label
            return item(identifier, view: label)

        case .approvalAllow:
            return approvalItem(identifier, approvalAction: .allowOnce, action: #selector(allowTapped))
        case .approvalAlways:
            return approvalItem(identifier, approvalAction: .alwaysAllow, action: #selector(alwaysTapped))
        case .approvalReject:
            return approvalItem(identifier, approvalAction: .reject, action: #selector(rejectTapped))
        default:
            return nil
        }
    }

    private func approvalItem(_ identifier: NSTouchBarItem.Identifier,
                              approvalAction: ApprovalAction,
                              action: Selector) -> NSCustomTouchBarItem {
        let button = ExpandedControlFactory.makeApprovalButton(
            action: approvalAction,
            target: self,
            action: action
        )
        return item(identifier, view: button)
    }

    private func item(_ identifier: NSTouchBarItem.Identifier, view: NSView) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = view
        return item
    }

    @objc private func sessionSegmentSelected(_ sender: NSSegmentedControl) {
        guard input.sessions.indices.contains(sender.selectedSegment) else { return }
        let sessionID = input.sessions[sender.selectedSegment].id
        machine.userActed()
        onSessionSelected?(sessionID)
        dismissPresentedBar()
    }

    @objc private func allowTapped() {
        approvalTapped(.allowOnce)
    }

    @objc private func alwaysTapped() {
        approvalTapped(.alwaysAllow)
    }

    @objc private func rejectTapped() {
        approvalTapped(.reject)
    }

    private func approvalTapped(_ action: ApprovalAction) {
        machine.userActed()
        onApproval?(action)
        dismissPresentedBar()
    }

    private struct StructuralFingerprint: Equatable {
        var sessionIDs: [String]
        var showsApproval: Bool

        init(sessionIDs: [String], showsApproval: Bool) {
            self.sessionIDs = sessionIDs
            self.showsApproval = showsApproval
        }

        init(input: ExpandedTouchBarInput) {
            sessionIDs = input.sessions.map(\.id)
            showsApproval = input.approvalSession != nil
        }
    }
}

private extension NSTouchBarItem.Identifier {
    static let sessions = Self("dev.agenticbar.expanded.sessions")
    static let stats = Self("dev.agenticbar.expanded.stats")
    static let approvalAllow = Self("dev.agenticbar.expanded.approval.allow")
    static let approvalAlways = Self("dev.agenticbar.expanded.approval.always")
    static let approvalReject = Self("dev.agenticbar.expanded.approval.reject")
}
