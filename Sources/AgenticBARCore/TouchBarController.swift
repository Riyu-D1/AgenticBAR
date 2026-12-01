import AppKit

/// Coordinates the single Control Strip tray button and its temporary
/// expanded system-modal bar. The real macOS Control Strip remains owned by
/// macOS; AgenticBAR only registers one tray item beside it.
public final class TouchBarController {
    public struct Input: Equatable {
        public var sessions: [AgentSession]
        public var selectedSessionID: String?
        public var approvalSession: AgentSession?
        public var reduceMotion: Bool

        public init(sessions: [AgentSession],
                    selectedSessionID: String?,
                    approvalSession: AgentSession?,
                    reduceMotion: Bool) {
            self.sessions = sessions
            self.selectedSessionID = selectedSessionID
            self.approvalSession = approvalSession
            self.reduceMotion = reduceMotion
        }
    }

    public var onSessionActivate: ((String) -> Void)?
    public var onApproval: ((ApprovalAction) -> Void)?
    public var onExpandedBarClosed: (() -> Void)?

    private let trayController = SystemTrayTouchBarController()
    private let expandedController = ExpandedTouchBarController()

    public init() {
        trayController.onTap = { [weak self] in
            self?.expandedController.expand()
        }
        expandedController.onSessionSelected = { [weak self] sessionID in
            self?.onSessionActivate?(sessionID)
        }
        expandedController.onApproval = { [weak self] action in
            self?.onApproval?(action)
        }
        expandedController.onDidClose = { [weak self] in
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
        expandedController.update(ExpandedTouchBarInput(
            sessions: input.sessions,
            selectedSessionID: input.selectedSessionID,
            approvalSession: input.approvalSession
        ))
    }

    public func expandExpandedBar() {
        trayController.reassertPresence()
        expandedController.expand()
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
