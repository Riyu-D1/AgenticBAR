import AppKit

public enum ExpandedContentStatus: Equatable {
    case sessions
    case empty
    case devinNotFound
    case devinNotInstalled
    case error(String)

    public var message: String {
        switch self {
        case .sessions: return ""
        case .empty: return "Devin is running, but no session is visible"
        case .devinNotFound: return "No Devin session yet. Start one in Terminal"
        case .devinNotInstalled: return "Devin CLI is not installed"
        case .error(let message): return message
        }
    }
}

public struct ExpandedTouchBarInput: Equatable {
    public var sessions: [AgentSession]
    public var selectedSessionID: String?
    public var approvalSession: AgentSession?
    public var stats: SessionStatsSummary
    public var status: ExpandedContentStatus
    public var autoCloseSeconds: TimeInterval
    public var reduceMotion: Bool

    public init(sessions: [AgentSession],
                selectedSessionID: String?,
                approvalSession: AgentSession?,
                stats: SessionStatsSummary,
                status: ExpandedContentStatus,
                autoCloseSeconds: TimeInterval = SessionTiming.expandedAutoCloseDelay,
                reduceMotion: Bool = false) {
        self.sessions = sessions
        self.selectedSessionID = selectedSessionID
        self.approvalSession = approvalSession
        self.stats = stats
        self.status = status
        self.autoCloseSeconds = autoCloseSeconds
        self.reduceMotion = reduceMotion
    }
}

/// Owns the temporary expanded system-modal bar. macOS still supplies its
/// system-modal close affordance; the leading in-bar button gives the same
/// close/back behaviour even when that system affordance is unavailable.
public final class ExpandedTouchBarController: NSObject, NSTouchBarDelegate {
    public var onSessionSelected: ((String) -> Void)?
    public var onApproval: ((ApprovalAction) -> Void)?
    public var onDidClose: (() -> Void)?

    private var input = ExpandedTouchBarInput(
        sessions: [],
        selectedSessionID: nil,
        approvalSession: nil,
        stats: SessionStatsSummary(running: 0, waiting: 0, doneToday: 0, totalActiveSeconds: 0, modelName: nil),
        status: .devinNotFound
    )
    private var machine = TouchBarExpansionStateMachine()
    private var touchBar: NSTouchBar?
    let sessionScrubberController = SessionScrubberController()
    private var statsLabel: NSTextField?
    private var statsWidthConstraint: NSLayoutConstraint?
    private var detailView: SessionDetailView?
    private var detailWidthConstraint: NSLayoutConstraint?
    private var messageLabel: NSTextField?
    private var presentedViews: [NSView] = []
    private var tickTimer: Timer?
    private var visibilityObservation: NSKeyValueObservation?
    private var structuralFingerprint = StructuralFingerprint(page: .list, sessionIDs: [], status: .devinNotFound, approvalSessionID: nil)
    private var dismissalGeneration = 0

    public var isExpanded: Bool {
        machine.isExpanded
    }

    public var currentPage: ExpandedNavigationPage {
        machine.page
    }

    public override init() {
        super.init()
        sessionScrubberController.configure { [weak self] session in
            self?.displayElapsed(for: session) ?? session.elapsedSeconds
        }
        sessionScrubberController.onSessionSelected = { [weak self] sessionID in
            self?.drillIntoSession(sessionID)
        }
    }

    public func update(_ input: ExpandedTouchBarInput) {
        self.input = input

        guard machine.isExpanded else { return }
        if case .detail(let sessionID) = machine.page,
           !input.sessions.contains(where: { $0.id == sessionID }) {
            machine.backToList(now: Date())
        }

        let fingerprint = StructuralFingerprint(input: input, page: machine.page)
        if fingerprint != structuralFingerprint {
            presentExpandedBar()
        } else {
            refreshDynamicControls()
        }
    }

    public func expand() {
        AgenticBarLog.touchBar.info("expanded bar expand requested")
        machine.expand(now: Date(), timeout: input.autoCloseSeconds)
        presentExpandedBar()
        scheduleTickTimer()
    }

    public func collapse() {
        AgenticBarLog.touchBar.info("expanded bar collapse requested")
        machine.collapse()
        dismissPresentedBar(animated: true)
    }

    public func toggle() {
        if machine.isExpanded {
            collapse()
        } else {
            expand()
        }
    }

    private func presentExpandedBar() {
        dismissalGeneration += 1
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = itemIdentifiers()
        bar.escapeKeyReplacementItemIdentifier = .escapeClose

        structuralFingerprint = StructuralFingerprint(input: input, page: machine.page)
        clearControlReferences()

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

    func itemIdentifiers() -> [NSTouchBarItem.Identifier] {
        if input.status != .sessions {
            return [.message]
        }
        // Note: flexibleSpace does not distribute inside a system-modal
        // Touch Bar, so widths are computed exactly by TouchBarLayoutPlanner.
        switch machine.page {
        case .list:
            return [.sessionList, .stats]
        case .detail:
            return [.navigation, .detail, .stats]
        }
    }

    private func dismissPresentedBar(animated: Bool) {
        tickTimer?.invalidate()
        tickTimer = nil
        guard animated, !input.reduceMotion, !presentedViews.isEmpty else {
            finishDismissal()
            return
        }

        dismissalGeneration += 1
        let generation = dismissalGeneration
        for view in presentedViews {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                view.animator().alphaValue = 0
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.19) { [weak self] in
            guard let self, self.dismissalGeneration == generation else { return }
            self.finishDismissal()
        }
    }

    private func finishDismissal() {
        let wasPresented = touchBar != nil
        tickTimer?.invalidate()
        tickTimer = nil
        visibilityObservation?.invalidate()
        visibilityObservation = nil
        if let touchBar {
            SystemModalTouchBar.dismiss(touchBar)
        }
        touchBar = nil
        clearControlReferences()
        if wasPresented {
            onDidClose?()
        }
    }

    private func systemModalWasClosedExternally() {
        AgenticBarLog.touchBar.info("expanded bar closed by system")
        machine.collapse()
        tickTimer?.invalidate()
        tickTimer = nil
        visibilityObservation?.invalidate()
        visibilityObservation = nil
        touchBar = nil
        clearControlReferences()
        onDidClose?()
    }

    private func clearControlReferences() {
        statsLabel = nil
        statsWidthConstraint = nil
        detailView = nil
        detailWidthConstraint = nil
        messageLabel = nil
        presentedViews.removeAll()
    }

    private func scheduleTickTimer() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let waiting = self.input.sessions.contains { $0.state == .waitingApproval }
            if self.machine.handleTimeout(now: Date(), isPaused: waiting) {
                AgenticBarLog.touchBar.info("expanded bar auto-collapse requested")
                self.dismissPresentedBar(animated: true)
                return
            }
            self.refreshDynamicControls()
        }
    }

    /// Sessions carry truthful active-time values computed by the runtime
    /// tracker at poll time. The bar must not add locally ticked wall-clock
    /// time on top of them, so these are passed through unchanged.
    private func displayElapsed(for session: AgentSession) -> TimeInterval? {
        session.elapsedSeconds
    }

    private func displayedStats() -> SessionStatsSummary {
        input.stats
    }

    private func currentStatsText() -> String {
        TouchBarAppearancePlanner.statsText(summary: displayedStats(), compact: true)
    }

    private func refreshDynamicControls() {
        sessionScrubberController.update(
            sessions: input.sessions,
            selectedSessionID: input.selectedSessionID
        )
        sessionScrubberController.refreshVisibleItems()
        statsLabel?.stringValue = currentStatsText()
        if case .detail(let sessionID) = machine.page,
           let session = input.sessions.first(where: { $0.id == sessionID }) {
            detailView?.update(session: session, displayElapsedSeconds: displayElapsed(for: session))
        }
        if input.status != .sessions {
            messageLabel?.stringValue = input.status.message
        }
        updateLayoutWidths()
    }

    /// Keeps the live item widths tied to the current measured stats text.
    /// Updating only the label string while leaving stale fixed widths was the
    /// root cause of later clipping as counts and working-time widths changed.
    private func updateLayoutWidths() {
        let measuredStatsWidth = Self.measureStatsTextWidth(currentStatsText())
        switch machine.page {
        case .list:
            let layout = TouchBarLayoutPlanner.listLayout(measuredStatsTextWidth: measuredStatsWidth)
            sessionScrubberController.setPreferredWidth(layout.scrubberWidth)
            statsWidthConstraint?.constant = layout.statsWidth
        case .detail:
            let layout = TouchBarLayoutPlanner.detailLayout(measuredStatsTextWidth: measuredStatsWidth)
            detailWidthConstraint?.constant = layout.detailWidth
            statsWidthConstraint?.constant = layout.statsWidth
        }
    }

    public func touchBar(_ touchBar: NSTouchBar,
                         makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case .navigation:
            let button = ExpandedControlFactory.makeNavigationButton(
                isDetail: machine.page != .list,
                target: self,
                action: #selector(navigationTapped)
            )
            return customItem(identifier, view: button)

        case .escapeClose:
            let button = NSButton(title: "", image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close") ?? NSImage(), target: self, action: #selector(escapeTapped))
            button.bezelStyle = .rounded
            button.setAccessibilityLabel("Close Devin sessions")
            let item = NSCustomTouchBarItem(identifier: identifier)
            item.view = button
            item.visibilityPriority = .high
            return item

        case .sessionList:
            sessionScrubberController.update(
                sessions: input.sessions,
                selectedSessionID: input.selectedSessionID
            )
            let statsText = currentStatsText()
            let layout = TouchBarLayoutPlanner.listLayout(measuredStatsTextWidth: Self.measureStatsTextWidth(statsText))
            sessionScrubberController.setPreferredWidth(layout.scrubberWidth)
            return customItem(identifier, view: sessionScrubberController.containerView)

        case .stats:
            let text = currentStatsText()
            let label = ExpandedControlFactory.makeStatsLabel(text: text)
            let statsWidth = TouchBarLayoutPlanner.statsWidth(measuredTextWidth: Self.measureStatsTextWidth(text))
            let widthConstraint = label.widthAnchor.constraint(equalToConstant: statsWidth)
            widthConstraint.isActive = true
            statsWidthConstraint = widthConstraint
            statsLabel = label
            let item = customItem(identifier, view: label)
            // Stats must survive width pressure: NSTouchBar drops the lowest
            // priority item first, and this information is the point of the bar.
            item.visibilityPriority = .high
            return item

        case .detail:
            guard case .detail(let sessionID) = machine.page,
                  let session = input.sessions.first(where: { $0.id == sessionID }) else { return nil }
            let view = SessionDetailView(
                session: session,
                displayElapsedSeconds: displayElapsed(for: session),
                showsApproval: input.approvalSession?.id == session.id,
                openTarget: self,
                openAction: #selector(openTerminalTapped),
                approvalTarget: self,
                approvalAction: #selector(approvalButtonTapped(_:)),
                copyTarget: self,
                copyAction: #selector(copyTaskTapped),
                width: TouchBarLayoutPlanner.detailLayout(
                    measuredStatsTextWidth: Self.measureStatsTextWidth(currentStatsText())
                ).detailWidth
            )
            let statsText = currentStatsText()
            let layout = TouchBarLayoutPlanner.detailLayout(measuredStatsTextWidth: Self.measureStatsTextWidth(statsText))
            let widthConstraint = view.widthAnchor.constraint(equalToConstant: layout.detailWidth)
            widthConstraint.isActive = true
            detailWidthConstraint = widthConstraint
            view.heightAnchor.constraint(equalToConstant: 30).isActive = true
            detailView = view
            return customItem(identifier, view: view)

        case .message:
            let label = ExpandedControlFactory.makeMessageLabel(text: input.status.message)
            label.widthAnchor.constraint(equalToConstant: 720).isActive = true
            messageLabel = label
            return customItem(identifier, view: label)

        default:
            return nil
        }
    }

    static func measureStatsTextWidth(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: 10.8, weight: .medium)
        ]).width
    }

    private func customItem(_ identifier: NSTouchBarItem.Identifier, view: NSView) -> NSCustomTouchBarItem {
        presentedViews.append(view)
        ExpandedControlFactory.fadeIn(view, reduceMotion: input.reduceMotion)
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = view
        return item
    }

    @objc private func navigationTapped() {
        handleNavigation()
    }

    func handleNavigation() {
        if machine.page != .list {
            machine.backToList(now: Date())
            presentExpandedBar()
        } else {
            collapse()
        }
    }

    @objc private func escapeTapped() {
        collapse()
    }

    func drillIntoSession(_ sessionID: String) {
        guard input.sessions.contains(where: { $0.id == sessionID }) else { return }
        machine.drillIntoSession(sessionID, now: Date())
        presentExpandedBar()
    }

    @objc private func openTerminalTapped() {
        guard case .detail(let sessionID) = machine.page else { return }
        machine.userActed()
        onSessionSelected?(sessionID)
        dismissPresentedBar(animated: true)
    }

    @objc private func copyTaskTapped() {
        guard case .detail(let sessionID) = machine.page,
              let session = input.sessions.first(where: { $0.id == sessionID }) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(session.taskName, forType: .string)
        machine.noteInteraction(now: Date())
    }

    @objc private func approvalButtonTapped(_ sender: NSButton) {
        let action: ApprovalAction
        if sender.title == "Always" {
            action = .alwaysAllow
        } else if sender.title == "Reject" {
            action = .reject
        } else {
            action = .allowOnce
        }
        machine.userActed()
        onApproval?(action)
        dismissPresentedBar(animated: true)
    }

    private struct StructuralFingerprint: Equatable {
        var page: ExpandedNavigationPage
        var sessionIDs: [String]
        var status: ExpandedContentStatus
        var approvalSessionID: String?

        init(page: ExpandedNavigationPage,
             sessionIDs: [String],
             status: ExpandedContentStatus,
             approvalSessionID: String?) {
            self.page = page
            self.sessionIDs = sessionIDs
            self.status = status
            self.approvalSessionID = approvalSessionID
        }

        init(input: ExpandedTouchBarInput, page: ExpandedNavigationPage) {
            self.page = page
            sessionIDs = input.sessions.map(\.id)
            status = input.status
            approvalSessionID = input.approvalSession?.id
        }
    }
}

private extension NSTouchBarItem.Identifier {
    static let navigation = Self("dev.agenticbar.expanded.navigation")
    static let escapeClose = Self("dev.agenticbar.expanded.escape-close")
    static let sessionList = Self("dev.agenticbar.expanded.session-list")
    static let stats = Self("dev.agenticbar.expanded.stats")
    static let detail = Self("dev.agenticbar.expanded.detail")
    static let message = Self("dev.agenticbar.expanded.message")
}
