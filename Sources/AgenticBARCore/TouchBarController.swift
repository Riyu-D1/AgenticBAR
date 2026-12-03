import AppKit

/// Coordinates the single Control Strip tray button and its temporary
/// expanded system-modal bar. The real macOS Control Strip remains owned by
/// macOS; AgenticBAR only registers one tray item beside it.
public final class TouchBarController {
    public struct Input: Equatable {
        public var sessions: [AgentSession]
        public var selectedSessionID: String?
        public var approvalSession: AgentSession?
        public var stats: SessionStatsSummary
        public var status: ExpandedContentStatus
        public var autoCloseSeconds: TimeInterval
        public var completionEventCount: Int
        public var reduceMotion: Bool

        public init(sessions: [AgentSession],
                    selectedSessionID: String?,
                    approvalSession: AgentSession?,
                    stats: SessionStatsSummary,
                    status: ExpandedContentStatus,
                    autoCloseSeconds: TimeInterval,
                    completionEventCount: Int,
                    reduceMotion: Bool) {
            self.sessions = sessions
            self.selectedSessionID = selectedSessionID
            self.approvalSession = approvalSession
            self.stats = stats
            self.status = status
            self.autoCloseSeconds = autoCloseSeconds
            self.completionEventCount = completionEventCount
            self.reduceMotion = reduceMotion
        }
    }

    public var onSessionActivate: ((String) -> Void)?
    public var onApproval: ((ApprovalAction) -> Void)?
    public var onExpandedBarClosed: (() -> Void)?

    private let trayController = SystemTrayTouchBarController()
    private let expandedController = ExpandedTouchBarController()
    private var lastCompletionEventCount: Int?

    public init() {
        trayController.onTap = { [weak self] in
            guard let self else { return }
            AgenticBarLog.touchBar.info("tray tap toggles expanded bar")
            self.trayController.reassertPresence()
            self.expandedController.toggle()
        }
        expandedController.onSessionSelected = { [weak self] sessionID in
            self?.onSessionActivate?(sessionID)
        }
        expandedController.onApproval = { [weak self] action in
            self?.onApproval?(action)
        }
        expandedController.onDidClose = { [weak self] in
            // A system-modal bar suppresses the mini Control Strip while it is
            // visible. macOS does not reliably re-show our tray item after the
            // modal is dismissed, so closing the expansion must re-assert the
            // already-installed item rather than leaving an empty strip.
            self?.trayController.reassertPresence()
            self?.onExpandedBarClosed?()
        }
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        if enabled {
            return trayController.install()
        }
        expandedController.collapse()
        trayController.uninstall()
        return true
    }

    public func show(_ input: Input) {
        trayController.update(TouchBarAppearancePlanner.trayAppearance(
            sessions: input.sessions,
            reduceMotion: input.reduceMotion
        ))
        if let lastCompletionEventCount {
            if input.completionEventCount > lastCompletionEventCount {
                trayController.performCompletionFlourish(reduceMotion: input.reduceMotion)
            }
        }
        lastCompletionEventCount = input.completionEventCount
        expandedController.update(ExpandedTouchBarInput(
            sessions: input.sessions,
            selectedSessionID: input.selectedSessionID,
            approvalSession: input.approvalSession,
            stats: input.stats,
            status: input.status,
            autoCloseSeconds: input.autoCloseSeconds,
            reduceMotion: input.reduceMotion
        ))
    }

    public func expandExpandedBar() {
        trayController.reassertPresence()
        expandedController.expand()
    }

    internal var trayButtonForTesting: NSButton? {
        trayController.installedButtonForTesting
    }

    /// Dev-only preview support: the `--cpu-probe detail` mode drills into
    /// the first fixture session so detail-page hardware captures are real.
    public func drillIntoSessionForPreview(_ sessionID: String) {
        expandedController.drillIntoSession(sessionID)
    }

    internal var expandedControllerForTesting: ExpandedTouchBarController {
        expandedController
    }

    public func collapseExpandedBar() {
        expandedController.collapse()
    }

    public func reassertTray() {
        trayController.reassertPresence()
    }

    /// Removes the tray item as well as the modal bar. Used on quit; simply
    /// ending a session only collapses the expansion and leaves the quiet tray
    /// button available for the next session.
    public func shutdown() {
        expandedController.collapse()
        trayController.uninstall()
    }
}
