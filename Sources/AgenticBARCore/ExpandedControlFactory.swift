import AppKit
import QuartzCore

private func measuredTouchBarButtonWidth(_ button: NSButton, minimum: CGFloat) -> CGFloat {
    // fittingSize gives icon-only buttons a very large empty bezel. They still
    // get a deliberate 44 pt minimum hit target, but do not steal text width
    // from the detail subtitle in approval states.
    if button.title.isEmpty {
        return ceil(max(44, minimum, button.intrinsicContentSize.width + 8))
    }
    return ceil(max(minimum, button.intrinsicContentSize.width, button.fittingSize.width))
}

public final class SessionDetailView: NSView {
    let stateImageView = NSImageView()
    let titleLabel = NSTextField(labelWithString: "")
    let subtitleLabel = NSTextField(labelWithString: "")
    let openButton: NSButton
    let copyButton: NSButton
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

        titleLabel.font = NSFont.systemFont(ofSize: 11.6, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.maximumNumberOfLines = 1
        addSubview(titleLabel)

        subtitleLabel.font = NSFont.systemFont(ofSize: 9.6, weight: .regular)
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

    /// Right-aligns measured action buttons and gives the text exactly the
    /// width that remains. Widths come from AppKit rather than hardcoded
    /// guesses, so a complete “Open Terminal” or approval label can never be
    /// squeezed into ellipsis by layout math.
    public override func layout() {
        super.layout()

        let iconSize: CGFloat = 18
        stateImageView.frame = NSRect(
            x: 0,
            y: (bounds.height - iconSize) / 2,
            width: iconSize,
            height: iconSize
        )

        let controlSpacing: CGFloat = 6
        let textGap: CGFloat = 8
        var rightEdge = bounds.width

        // Placing from right to left preserves the desired visual order:
        // Allow, Always, Reject, then copy/open to their left.
        for button in approvalButtons.reversed() {
            let width = measuredTouchBarButtonWidth(button, minimum: 74)
            rightEdge -= width
            button.frame = NSRect(x: rightEdge, y: 1, width: width, height: 28)
            rightEdge -= controlSpacing
        }

        let copyWidth = measuredTouchBarButtonWidth(copyButton, minimum: 34)
        rightEdge -= copyWidth
        copyButton.frame = NSRect(x: rightEdge, y: 1, width: copyWidth, height: 28)
        rightEdge -= controlSpacing

        let openWidth = measuredTouchBarButtonWidth(openButton, minimum: 112)
        rightEdge -= openWidth
        openButton.frame = NSRect(x: rightEdge, y: 1, width: openWidth, height: 28)
        rightEdge -= textGap

        let textX: CGFloat = 24
        let textWidth = max(0, rightEdge - textX)
        let titleHeight: CGFloat = 13
        let subtitleHeight: CGFloat = 11
        let lineGap: CGFloat = 2
        let textBlockHeight = titleHeight + subtitleHeight + lineGap
        let subtitleY = floor((bounds.height - textBlockHeight) / 2)
        let titleY = subtitleY + subtitleHeight + lineGap

        titleLabel.frame = NSRect(x: textX, y: titleY, width: textWidth, height: titleHeight)
        subtitleLabel.frame = NSRect(x: textX, y: subtitleY, width: textWidth, height: subtitleHeight)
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
        button.widthAnchor.constraint(equalToConstant: TouchBarLayoutPlanner.navigationWidth).isActive = true
        button.heightAnchor.constraint(equalToConstant: 28).isActive = true
        button.setAccessibilityLabel(title)
        return button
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
        if let cell = button.cell as? NSButtonCell {
            cell.lineBreakMode = .byTruncatingTail
        }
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
