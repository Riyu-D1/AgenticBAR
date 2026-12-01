import AppKit

public final class TouchBarController: NSObject, NSTouchBarDelegate {
    public struct Input: Equatable {
        public var sessions: [AgentSession]
        public var focusedSessionID: String?
        public var approvalSession: AgentSession?
        public var pinnedControls: [SystemControl]

        public init(sessions: [AgentSession],
                    focusedSessionID: String?,
                    approvalSession: AgentSession?,
                    pinnedControls: [SystemControl]) {
            self.sessions = sessions
            self.focusedSessionID = focusedSessionID
            self.approvalSession = approvalSession
            self.pinnedControls = pinnedControls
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
        var identifiers: [NSTouchBarItem.Identifier] = [.escapeKey]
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
        if identifier == .escapeKey {
            return textButton(identifier, title: "esc", action: #selector(escapeTapped))
        }
        if let session = sessionsByIdentifier[identifier.rawValue] {
            return sessionItem(identifier, session: session)
        }

        switch identifier {
        case .approvalAllow:
            return textButton(identifier, title: "Allow", action: #selector(allowTapped))
        case .approvalAlways:
            return textButton(identifier, title: "Always", action: #selector(alwaysTapped))
        case .approvalReject:
            let item = textButton(identifier, title: "Reject", action: #selector(rejectTapped))
            (item.view as? NSButton)?.bezelColor = NSColor(srgbRed: 0.45, green: 0.12, blue: 0.10, alpha: 1)
            return item
        case .controlBrightnessDown:
            return controlItem(identifier, control: .brightnessDown, symbol: "sun.min", fallbackTitle: "B-")
        case .controlBrightnessUp:
            return controlItem(identifier, control: .brightnessUp, symbol: "sun.max", fallbackTitle: "B+")
        case .controlVolumeDown:
            return controlItem(identifier, control: .volumeDown, symbol: "speaker.wave.1", fallbackTitle: "V-")
        case .controlVolumeUp:
            return controlItem(identifier, control: .volumeUp, symbol: "speaker.wave.3", fallbackTitle: "V+")
        case .controlMute:
            return controlItem(identifier, control: .mute, symbol: "speaker.slash", fallbackTitle: "Mute")
        default:
            return nil
        }
    }

    private func sessionItem(_ identifier: NSTouchBarItem.Identifier,
                             session: AgentSession) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        let button = SessionPillButton(frame: .zero)
        let focused = session.id == presentedInput?.focusedSessionID
        button.attributedTitle = attributedSessionTitle(for: session, focused: focused)
        button.bezelColor = focused
            ? NSColor(white: 0.28, alpha: 1)
            : NSColor(white: 0.16, alpha: 1)
        button.setAccessibilityLabel("\(session.taskName), \(accessibilityState(for: session.state))")
        button.tapAction = { [weak self] in self?.onSessionTap?(session.id) }
        button.longPressAction = { [weak self] in self?.onSessionLongPress?(session.id) }
        if let cell = button.cell as? NSButtonCell {
            cell.lineBreakMode = .byTruncatingTail
        }
        button.widthAnchor.constraint(lessThanOrEqualToConstant: 170).isActive = true
        item.view = button
        return item
    }

    private func attributedSessionTitle(for session: AgentSession, focused: Bool) -> NSAttributedString {
        let dotColor: NSColor
        switch session.state {
        case .working: dotColor = .systemOrange
        case .waitingApproval: dotColor = .systemRed
        case .idle: dotColor = .systemGreen
        }

        let font = NSFont.systemFont(ofSize: 13, weight: focused ? .semibold : .regular)
        let result = NSMutableAttributedString()
        result.append(NSAttributedString(string: "● ", attributes: [
            .foregroundColor: dotColor,
            .font: font
        ]))
        result.append(NSAttributedString(
            string: DevinWindowTitleParser.shortenedTaskName(session.taskName, maximumCharacters: 18),
            attributes: [
                .foregroundColor: focused ? NSColor.white : NSColor(white: 0.78, alpha: 1),
                .font: font
            ]
        ))
        return result
    }

    private func accessibilityState(for state: SessionState) -> String {
        switch state {
        case .working: return "working"
        case .waitingApproval: return "waiting for approval"
        case .idle: return "idle"
        }
    }

    private func textButton(_ identifier: NSTouchBarItem.Identifier,
                            title: String,
                            action: Selector) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = NSButton(title: title, target: self, action: action)
        return item
    }

    private func controlItem(_ identifier: NSTouchBarItem.Identifier,
                             control: SystemControl,
                             symbol: String,
                             fallbackTitle: String) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        let button = NSButton(title: fallbackTitle, target: self, action: #selector(systemControlTapped(_:)))
        button.identifier = NSUserInterfaceItemIdentifier(control.rawValue)
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: control.rawValue) {
            image.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
            button.title = ""
        }
        item.view = button
        return item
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

private final class SessionPillButton: NSButton {
    var tapAction: (() -> Void)?
    var longPressAction: (() -> Void)?
    private var longPressFired = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        bezelStyle = .rounded

        let click = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
        click.allowedTouchTypes = .direct
        addGestureRecognizer(click)

        let longPress = NSPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.55
        longPress.allowedTouchTypes = .direct
        addGestureRecognizer(longPress)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleClick() {
        if longPressFired {
            longPressFired = false
            return
        }
        tapAction?()
    }

    @objc private func handleLongPress(_ recognizer: NSPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        longPressFired = true
        longPressAction?()
    }
}

private extension NSTouchBarItem.Identifier {
    static let escapeKey = Self("dev.agenticbar.escape")
    static let approvalAllow = Self("dev.agenticbar.approval.allow")
    static let approvalAlways = Self("dev.agenticbar.approval.always")
    static let approvalReject = Self("dev.agenticbar.approval.reject")
    static let controlBrightnessDown = Self("dev.agenticbar.control.brightness-down")
    static let controlBrightnessUp = Self("dev.agenticbar.control.brightness-up")
    static let controlVolumeDown = Self("dev.agenticbar.control.volume-down")
    static let controlVolumeUp = Self("dev.agenticbar.control.volume-up")
    static let controlMute = Self("dev.agenticbar.control.mute")
}
