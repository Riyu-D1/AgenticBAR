import AppKit

/// Builds the real controls used both by the system-modal Touch Bar and by
/// the offscreen preview renderer.
public enum TouchBarViewFactory {
    public static func makeEscapeButton() -> NSButton {
        let button = NSButton(title: "esc", target: nil, action: nil)
        button.bezelColor = NSColor(white: 0.13, alpha: 1)
        button.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        return button
    }

    public static func makeMarkView(animation: MarkAnimation) -> AgentMarkView {
        let view = AgentMarkView(frame: NSRect(x: 0, y: 0, width: 32, height: 30))
        view.apply(animation: animation)
        return view
    }

    public static func makePill(session: AgentSession,
                                focused: Bool,
                                plan: TouchBarAnimationPlan) -> SessionPillButton {
        let button = SessionPillButton(frame: .zero)
        button.attributedTitle = attributedSessionTitle(for: session, focused: focused)
        button.bezelColor = focused
            ? NSColor(white: 0.28, alpha: 1)
            : NSColor(white: 0.16, alpha: 1)
        button.setAccessibilityLabel("\(session.taskName), \(accessibilityState(for: session.state))")
        if let cell = button.cell as? NSButtonCell {
            cell.lineBreakMode = .byTruncatingTail
        }
        button.widthAnchor.constraint(lessThanOrEqualToConstant: 170).isActive = true
        button.setShimmerEnabled(session.state == .working && plan.pill == .shimmer)
        if plan.sessionTransition == .crossfade {
            TouchBarViewEffects.crossfadeIn(button)
        }
        return button
    }

    public static func makeApprovalButton(action: ApprovalAction,
                                          plan: TouchBarAnimationPlan) -> NSButton {
        let button: NSButton
        switch action {
        case .allowOnce:
            button = NSButton(title: "Allow", target: nil, action: nil)
            button.bezelColor = NSColor(srgbRed: 0.08, green: 0.31, blue: 0.24, alpha: 1)
        case .alwaysAllow:
            button = NSButton(title: "Always", target: nil, action: nil)
            button.bezelColor = NSColor(srgbRed: 0.14, green: 0.25, blue: 0.44, alpha: 1)
        case .reject:
            button = NSButton(title: "Reject", target: nil, action: nil)
            button.bezelColor = NSColor(srgbRed: 0.45, green: 0.12, blue: 0.10, alpha: 1)
        }
        button.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        if plan.approval == .slideIn {
            let delay: TimeInterval
            switch action {
            case .allowOnce: delay = 0
            case .alwaysAllow: delay = 0.05
            case .reject: delay = 0.10
            }
            TouchBarViewEffects.slideIn(button, distance: 22, delay: delay)
        }
        return button
    }

    public static func makeSystemControlButton(control: SystemControl) -> NSButton {
        let button = NSButton(title: fallbackTitle(for: control), target: nil, action: nil)
        button.identifier = NSUserInterfaceItemIdentifier(control.rawValue)
        button.bezelColor = NSColor(white: 0.13, alpha: 1)
        if let image = NSImage(systemSymbolName: symbol(for: control), accessibilityDescription: control.rawValue) {
            image.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
            button.title = ""
        }
        return button
    }

    public static func attributedSessionTitle(for session: AgentSession, focused: Bool) -> NSAttributedString {
        let dotColor: NSColor
        switch session.state {
        case .working: dotColor = .systemOrange
        case .waitingApproval: dotColor = .systemRed
        case .done: dotColor = .systemTeal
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

    private static func accessibilityState(for state: SessionState) -> String {
        switch state {
        case .working: return "working"
        case .waitingApproval: return "waiting for approval"
        case .done: return "done"
        case .idle: return "idle"
        }
    }

    private static func symbol(for control: SystemControl) -> String {
        switch control {
        case .brightnessDown: return "sun.min"
        case .brightnessUp: return "sun.max"
        case .volumeDown: return "speaker.wave.1"
        case .volumeUp: return "speaker.wave.3"
        case .mute: return "speaker.slash"
        }
    }

    private static func fallbackTitle(for control: SystemControl) -> String {
        switch control {
        case .brightnessDown: return "B-"
        case .brightnessUp: return "B+"
        case .volumeDown: return "V-"
        case .volumeUp: return "V+"
        case .mute: return "Mute"
        }
    }
}
