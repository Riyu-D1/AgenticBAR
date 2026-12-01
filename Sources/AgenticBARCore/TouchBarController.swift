import AppKit

public final class TouchBarController: NSObject, NSTouchBarDelegate {
    public struct Input: Equatable {
        public var sessions: [AgentSession]
        public var focusedSessionID: String?
        public var approvalSession: AgentSession?
        public var pinnedControls: [SystemControl]
        public var reduceMotion: Bool

        public init(sessions: [AgentSession],
                    focusedSessionID: String?,
                    approvalSession: AgentSession?,
                    pinnedControls: [SystemControl],
                    reduceMotion: Bool) {
            self.sessions = sessions
            self.focusedSessionID = focusedSessionID
            self.approvalSession = approvalSession
            self.pinnedControls = pinnedControls
            self.reduceMotion = reduceMotion
        }
    }

    public var onEscape: (() -> Void)?
    public var onSessionTap: ((String) -> Void)?
    public var onSessionLongPress: ((String) -> Void)?
    public var onApproval: ((ApprovalAction) -> Void)?
    public var onSystemControl: ((SystemControl) -> Void)?

    private let sessionIdentifierPrefix = "dev.agenticbar.session."
    private var presentedBar: NSTouchBar?
    private var presentedInput: Input?
    private var sessionsByIdentifier: [String: AgentSession] = [:]

    public override init() {
        super.init()
    }

    public func show(_ input: Input) {
        guard SystemModalTouchBar.isSupported else { return }
        guard presentedInput != input else { return }

        sessionsByIdentifier = Dictionary(
            uniqueKeysWithValues: input.sessions.map { (sessionIdentifierPrefix + $0.id, $0) }
        )

        let bar = NSTouchBar()
        bar.delegate = self
        var identifiers: [NSTouchBarItem.Identifier] = [.escapeKey, .agentMark]
        identifiers += input.sessions.map { NSTouchBarItem.Identifier(sessionIdentifierPrefix + $0.id) }
        if input.approvalSession != nil {
            identifiers += [.approvalAllow, .approvalAlways, .approvalReject]
        }
        identifiers.append(.flexibleSpace)
        identifiers += input.pinnedControls.map(controlIdentifier(for:))
        bar.defaultItemIdentifiers = identifiers

        dismiss()
        SystemModalTouchBar.present(bar)
        presentedBar = bar
        presentedInput = input
    }

    public func dismiss() {
        guard let bar = presentedBar else { return }
        SystemModalTouchBar.dismiss(bar)
        presentedBar = nil
        presentedInput = nil
    }

    public func touchBar(_ touchBar: NSTouchBar,
                         makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard let input = presentedInput else { return nil }
        let visualState = TouchBarAnimationPlanner.aggregateState(
            sessions: input.sessions,
            approvalSession: input.approvalSession
        )
        let plan = TouchBarAnimationPlanner.plan(for: visualState, reduceMotion: input.reduceMotion)

        if identifier == .escapeKey {
            let button = TouchBarViewFactory.makeEscapeButton()
            button.target = self
            button.action = #selector(escapeTapped)
            return item(identifier, view: button)
        }
        if identifier == .agentMark {
            return item(identifier, view: TouchBarViewFactory.makeMarkView(animation: plan.mark))
        }
        if let session = sessionsByIdentifier[identifier.rawValue] {
            let focused = session.id == input.focusedSessionID
            let button = TouchBarViewFactory.makePill(session: session, focused: focused, plan: plan)
            button.tapAction = { [weak self] in self?.onSessionTap?(session.id) }
            button.longPressAction = { [weak self] in self?.onSessionLongPress?(session.id) }
            return item(identifier, view: button)
        }

        switch identifier {
        case .approvalAllow:
            return approvalItem(identifier, action: .allowOnce, selector: #selector(allowTapped), plan: plan)
        case .approvalAlways:
            return approvalItem(identifier, action: .alwaysAllow, selector: #selector(alwaysTapped), plan: plan)
        case .approvalReject:
            return approvalItem(identifier, action: .reject, selector: #selector(rejectTapped), plan: plan)
        case .controlBrightnessDown:
            return controlItem(identifier, control: .brightnessDown)
        case .controlBrightnessUp:
            return controlItem(identifier, control: .brightnessUp)
        case .controlVolumeDown:
            return controlItem(identifier, control: .volumeDown)
        case .controlVolumeUp:
            return controlItem(identifier, control: .volumeUp)
        case .controlMute:
            return controlItem(identifier, control: .mute)
        default:
            return nil
        }
    }

    private func item(_ identifier: NSTouchBarItem.Identifier, view: NSView) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = view
        return item
    }

    private func approvalItem(_ identifier: NSTouchBarItem.Identifier,
                              action approvalAction: ApprovalAction,
                              selector: Selector,
                              plan: TouchBarAnimationPlan) -> NSCustomTouchBarItem {
        let button = TouchBarViewFactory.makeApprovalButton(action: approvalAction, plan: plan)
        button.target = self
        button.action = selector
        return item(identifier, view: button)
    }

    private func controlItem(_ identifier: NSTouchBarItem.Identifier,
                             control: SystemControl) -> NSCustomTouchBarItem {
        let button = TouchBarViewFactory.makeSystemControlButton(control: control)
        button.target = self
        button.action = #selector(systemControlTapped(_:))
        return item(identifier, view: button)
    }

    private func controlIdentifier(for control: SystemControl) -> NSTouchBarItem.Identifier {
        switch control {
        case .brightnessDown: return .controlBrightnessDown
        case .brightnessUp: return .controlBrightnessUp
        case .volumeDown: return .controlVolumeDown
        case .volumeUp: return .controlVolumeUp
        case .mute: return .controlMute
        }
    }

    @objc private func escapeTapped() {
        onEscape?()
    }

    @objc private func allowTapped() {
        onApproval?(.allowOnce)
    }

    @objc private func alwaysTapped() {
        onApproval?(.alwaysAllow)
    }

    @objc private func rejectTapped() {
        onApproval?(.reject)
    }

    @objc private func systemControlTapped(_ sender: NSButton) {
        guard let rawValue = sender.identifier?.rawValue,
              let control = SystemControl(rawValue: rawValue) else { return }
        onSystemControl?(control)
    }
}

private extension NSTouchBarItem.Identifier {
    static let escapeKey = Self("dev.agenticbar.escape")
    static let agentMark = Self("dev.agenticbar.agent-mark")
    static let approvalAllow = Self("dev.agenticbar.approval.allow")
    static let approvalAlways = Self("dev.agenticbar.approval.always")
    static let approvalReject = Self("dev.agenticbar.approval.reject")
    static let controlBrightnessDown = Self("dev.agenticbar.control.brightness-down")
    static let controlBrightnessUp = Self("dev.agenticbar.control.brightness-up")
    static let controlVolumeDown = Self("dev.agenticbar.control.volume-down")
    static let controlVolumeUp = Self("dev.agenticbar.control.volume-up")
    static let controlMute = Self("dev.agenticbar.control.mute")
}
