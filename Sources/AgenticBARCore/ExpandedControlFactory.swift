import AppKit
import QuartzCore

private final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

public final class SessionPillButton: NSButton {
    public let sessionID: String
    private let dotView = PassthroughView()
    private let progressTrackView = PassthroughView()
    private let progressView = PassthroughView()
    private var progress: CGFloat = 0

    public init(session: AgentSession,
                displayElapsedSeconds: TimeInterval?,
                isSelected: Bool,
                target: AnyObject?,
                action: Selector?) {
        sessionID = session.id
        super.init(frame: NSRect(x: 0, y: 0, width: 180, height: 24))
        title = ""
        self.target = target
        self.action = action
        bezelStyle = .rounded
        isBordered = true
        wantsLayer = true
        font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        if let cell = cell as? NSButtonCell {
            cell.lineBreakMode = .byTruncatingMiddle
        }

        progressTrackView.wantsLayer = true
        progressView.wantsLayer = true
        dotView.wantsLayer = true
        progressTrackView.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.10).cgColor
        progressView.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.30).cgColor
        dotView.layer?.cornerRadius = 3
        addSubview(progressTrackView)
        addSubview(progressView)
        addSubview(dotView)
        update(session: session, displayElapsedSeconds: displayElapsedSeconds, isSelected: isSelected)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(session: AgentSession,
                       displayElapsedSeconds: TimeInterval?,
                       isSelected: Bool) {
        title = "  " + TouchBarAppearancePlanner.pillTitle(for: session, elapsedSeconds: displayElapsedSeconds)
        setAccessibilityLabel("\(session.taskName), \(TouchBarAppearancePlanner.longStateName(for: session.state))")
        dotView.layer?.backgroundColor = ExpandedControlFactory.stateColor(for: session.state).cgColor
        // The thin indicator shows live context-window fill when Devin reports
        // it. An elapsed/3600 fill saturated after an hour and conveyed nothing.
        if let percent = session.contextUsagePercent {
            progress = min(1, max(0, CGFloat(percent) / 100))
        } else {
            progress = 0
        }
        layer?.borderWidth = isSelected ? 1 : 0
        layer?.borderColor = NSColor.white.withAlphaComponent(isSelected ? 0.32 : 0).cgColor
        layer?.cornerRadius = 5
        needsLayout = true
    }

    public override func layout() {
        super.layout()
        let height = bounds.height
        dotView.frame = NSRect(x: 8, y: height / 2 - 3, width: 6, height: 6)
        progressTrackView.frame = NSRect(x: 5, y: 2, width: max(0, bounds.width - 10), height: 1.5)
        progressView.frame = NSRect(x: 5, y: 2, width: max(0, bounds.width - 10) * progress, height: 1.5)
    }
}

public final class SessionDetailView: NSView {
    private let stateImageView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let openButton: NSButton
    private let copyButton: NSButton
    private var approvalButtons: [NSButton] = []

    public init(session: AgentSession,
                displayElapsedSeconds: TimeInterval?,
                showsApproval: Bool,
                openTarget: AnyObject?,
                openAction: Selector?,
                approvalTarget: AnyObject?,
                approvalAction: Selector?,
                copyTarget: AnyObject? = nil,
                copyAction: Selector? = nil,
                width: CGFloat = 640) {
        openButton = ExpandedControlFactory.makeTextButton(
            title: "Open Terminal",
            symbolName: "terminal",
            target: openTarget,
            action: openAction
        )
        copyButton = ExpandedControlFactory.makeTextButton(
            title: "",
            symbolName: "doc.on.doc",
            target: copyTarget,
            action: copyAction
        )
        copyButton.setAccessibilityLabel("Copy task name")
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        wantsLayer = true

        stateImageView.imageScaling = .scaleProportionallyDown
        addSubview(stateImageView)

        titleLabel.font = NSFont.systemFont(ofSize: 12.2, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.maximumNumberOfLines = 1
        addSubview(titleLabel)

        subtitleLabel.font = NSFont.systemFont(ofSize: 10.2, weight: .regular)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.maximumNumberOfLines = 1
        addSubview(subtitleLabel)

        addSubview(openButton)
        addSubview(copyButton)

        if showsApproval {
            for action in [ApprovalAction.allowOnce, .alwaysAllow, .reject] {
                let button = ExpandedControlFactory.makeApprovalButton(
                    action: action,
                    target: approvalTarget,
                    action: approvalAction
                )
                addSubview(button)
                approvalButtons.append(button)
            }
        }
        update(session: session, displayElapsedSeconds: displayElapsedSeconds)
    }

    /// Right-aligns the action buttons and gives the text whatever width
    /// remains, so the view fits the planner-provided width exactly instead
    /// of relying on fixed positions that push stats off the bar.
    public override func layout() {
        super.layout()
        stateImageView.frame = NSRect(x: 0, y: 4, width: 19, height: 19)

        var rightEdge = bounds.width
        for button in approvalButtons.reversed() {
            let width: CGFloat = button.title == "Always" ? 82 : 74
            rightEdge -= width
            button.frame = NSRect(x: rightEdge, y: 2, width: width, height: 26)
            rightEdge -= 6
        }
        rightEdge -= 34
        copyButton.frame = NSRect(x: rightEdge, y: 2, width: 34, height: 26)
        rightEdge -= 6 + 112
        openButton.frame = NSRect(x: rightEdge, y: 2, width: 112, height: 26)
        rightEdge -= 8

        let textWidth = max(80, rightEdge - 25)
        titleLabel.frame = NSRect(x: 25, y: 13, width: textWidth, height: 15)
        subtitleLabel.frame = NSRect(x: 25, y: 1, width: textWidth, height: 13)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(session: AgentSession, displayElapsedSeconds: TimeInterval?) {
        titleLabel.stringValue = session.taskName
        subtitleLabel.stringValue = TouchBarAppearancePlanner.detailSubtitle(
            for: session,
            elapsedSeconds: displayElapsedSeconds
        )
        let symbolName = ExpandedControlFactory.symbolName(for: session.state)
        stateImageView.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: TouchBarAppearancePlanner.longStateName(for: session.state))
        stateImageView.contentTintColor = ExpandedControlFactory.stateColor(for: session.state)
    }
}

/// Creates the controls inside the expanded system-modal bar using SF Symbols,
/// system fonts, native bezels, and system colours.
public enum ExpandedControlFactory {
    public static func makeNavigationButton(isDetail: Bool,
                                            target: AnyObject?,
                                            action: Selector?) -> NSButton {
        let symbolName = isDetail ? "chevron.left" : "xmark"
        let title = isDetail ? "Back" : "Close"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: title) ?? NSImage()
        let button = NSButton(image: image, target: target, action: action)
        button.imagePosition = .imageOnly
        button.widthAnchor.constraint(equalToConstant: 38).isActive = true
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        button.setAccessibilityLabel(title)
        return button
    }

    public static func makeSessionButton(session: AgentSession,
                                         displayElapsedSeconds: TimeInterval?,
                                         isSelected: Bool,
                                         target: AnyObject?,
                                         action: Selector?) -> SessionPillButton {
        SessionPillButton(
            session: session,
            displayElapsedSeconds: displayElapsedSeconds,
            isSelected: isSelected,
            target: target,
            action: action
        )
    }

    public static func makeStatsLabel(text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 10.8, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.alignment = .right
        label.setAccessibilityLabel("Devin session statistics")
        return label
    }

    public static func makeMessageLabel(text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        label.lineBreakMode = .byTruncatingMiddle
        label.maximumNumberOfLines = 1
        return label
    }

    public static func makeApprovalButton(action approvalAction: ApprovalAction,
                                          target: AnyObject?,
                                          action selector: Selector?) -> NSButton {
        let title: String
        let symbolName: String
        switch approvalAction {
        case .allowOnce:
            title = "Allow"
            symbolName = "checkmark"
        case .alwaysAllow:
            title = "Always"
            symbolName = "checkmark.circle"
        case .reject:
            title = "Reject"
            symbolName = "xmark"
        }
        let button = makeTextButton(title: title, symbolName: symbolName, target: target, action: selector)
        if approvalAction == .reject {
            button.hasDestructiveAction = true
        }
        return button
    }

    public static func makeTextButton(title: String,
                                      symbolName: String,
                                      target: AnyObject?,
                                      action: Selector?) -> NSButton {
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: title)
        let button = NSButton(title: title, image: image ?? NSImage(), target: target, action: action)
        button.imagePosition = .imageLeft
        button.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        return button
    }

    public static func stateColor(for state: SessionState) -> NSColor {
        switch state {
        case .working: return .systemBlue
        case .waitingApproval: return .systemOrange
        case .done: return .systemGreen
        case .idle: return .secondaryLabelColor
        case .error: return .systemRed
        }
    }

    public static func symbolName(for state: SessionState) -> String {
        switch state {
        case .working: return "bolt.fill"
        case .waitingApproval: return "exclamationmark.triangle.fill"
        case .done: return "checkmark.circle.fill"
        case .idle: return "pause.circle"
        case .error: return "xmark.octagon.fill"
        }
    }

    public static func fadeIn(_ view: NSView, reduceMotion: Bool) {
        guard !reduceMotion else {
            view.alphaValue = 1
            return
        }
        view.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            view.animator().alphaValue = 1
        }
    }
}
