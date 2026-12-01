import AppKit

/// Creates the controls inside the expanded system-modal bar. These are all
/// AppKit-native controls created with Touch Bar-aware convenience APIs; no
/// system Control Strip buttons are copied or reimplemented.
public enum ExpandedControlFactory {
    public static func makeSessionControl(sessions: [AgentSession],
                                          selectedSessionID: String?,
                                          target: AnyObject?,
                                          action: Selector?) -> NSSegmentedControl {
        let labels = sessions.map(TouchBarAppearancePlanner.segmentTitle(for:))
        let control = NSSegmentedControl(
            labels: labels,
            trackingMode: .selectOne,
            target: target,
            action: action
        )
        control.segmentStyle = .rounded
        control.selectedSegment = sessions.firstIndex(where: { $0.id == selectedSessionID }) ?? 0

        for (index, session) in sessions.enumerated() {
            if let image = NSImage(
                systemSymbolName: symbolName(for: session.state),
                accessibilityDescription: accessibilityStateName(for: session.state)
            ) {
                image.isTemplate = true
                control.setImage(image, forSegment: index)
                control.setImageScaling(.scaleProportionallyDown, forSegment: index)
            }
        }
        control.setAccessibilityLabel("Devin sessions")
        return control
    }

    public static func makeStatsLabel(text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.setAccessibilityLabel("Devin session statistics")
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

        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: title)
        let button = NSButton(title: title, image: image ?? NSImage(), target: target, action: selector)
        button.imagePosition = .imageLeft
        if approvalAction == .reject {
            button.hasDestructiveAction = true
        }
        return button
    }

    public static func makePreviewCloseButton(target: AnyObject?, action: Selector?) -> NSButton {
        let image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close") ?? NSImage()
        let button = NSButton(image: image, target: target, action: action)
        button.imagePosition = .imageOnly
        return button
    }

    private static func symbolName(for state: SessionState) -> String {
        switch state {
        case .working: return "bolt.fill"
        case .waitingApproval: return "exclamationmark.triangle.fill"
        case .done: return "checkmark.circle.fill"
        case .idle: return "pause.circle"
        }
    }

    private static func accessibilityStateName(for state: SessionState) -> String {
        switch state {
        case .working: return "working"
        case .waitingApproval: return "waiting for approval"
        case .done: return "done"
        case .idle: return "idle"
        }
    }
}
