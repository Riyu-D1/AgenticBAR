import AppKit

public enum TouchBarSymbolFactory {
    public static func image(for state: SessionState,
                             variableValue: Double = 1,
                             pointSize: CGFloat = 15,
                             weight: NSFont.Weight = .semibold) -> NSImage? {
        let name: String
        switch state {
        case .working: name = "waveform"
        case .waitingApproval: name = "exclamationmark.triangle.fill"
        case .done: name = "checkmark.circle.fill"
        case .idle: name = "pause.circle"
        case .error: name = "xmark.octagon.fill"
        }
        let base: NSImage?
        if state == .working {
            base = NSImage(systemSymbolName: name, variableValue: min(1, max(0, variableValue)), accessibilityDescription: "working")
                ?? NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: "working")
        } else {
            base = NSImage(systemSymbolName: name, accessibilityDescription: TouchBarAppearancePlanner.longStateName(for: state))
        }
        guard let base else { return nil }
        let color = ExpandedControlFactory.stateColor(for: state)
        let sizing = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight, scale: .medium)
        let colorConfig = NSImage.SymbolConfiguration(hierarchicalColor: color)
        return base.withSymbolConfiguration(sizing.applying(colorConfig)) ?? base
    }

    public static func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let rounded = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size) {
            return rounded
        }
        return NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
    }
}

/// The content view for one native scrubber item. The scrubber owns selection,
/// momentum, press feedback and insertion/removal animation; this view only
/// carries session content with system symbols and type.
public final class SessionScrubberItemView: NSScrubberItemView {
    private let symbolView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "")

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        symbolView.frame = NSRect(x: 8, y: 7, width: 16, height: 16)
        symbolView.imageScaling = .scaleProportionallyDown
        addSubview(symbolView)

        titleLabel.font = TouchBarSymbolFactory.roundedFont(size: 11.5, weight: .medium)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.maximumNumberOfLines = 1
        titleLabel.frame = NSRect(x: 29, y: 13, width: 137, height: 14)
        addSubview(titleLabel)

        timeLabel.font = TouchBarSymbolFactory.roundedFont(size: 9.5, weight: .regular)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.maximumNumberOfLines = 1
        timeLabel.frame = NSRect(x: 29, y: 2, width: 70, height: 11)
        addSubview(timeLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(session: AgentSession, displayElapsedSeconds: TimeInterval?) {
        titleLabel.stringValue = session.taskName
        timeLabel.stringValue = TouchBarAppearancePlanner.compactElapsed(displayElapsedSeconds ?? session.elapsedSeconds)
        let progress = min(1, max(0.15, (displayElapsedSeconds ?? session.elapsedSeconds ?? 0) / 3_600))
        symbolView.image = TouchBarSymbolFactory.image(for: session.state, variableValue: progress)
        setAccessibilityLabel("\(session.taskName), \(TouchBarAppearancePlanner.longStateName(for: session.state)), \(timeLabel.stringValue)")
    }
}

/// Owns scrubber data and applies session changes with native insertion,
/// removal and reload animation rather than rebuilding the control.
public final class SessionScrubberController: NSObject, NSScrubberDataSource, NSScrubberDelegate {
    public var onSessionSelected: ((String) -> Void)?
    public var onSessionLongPressed: ((String) -> Void)?

    public let scrubber = NSScrubber()
    private let reuseIdentifier = NSUserInterfaceItemIdentifier("dev.agenticbar.session")
    private var sessions: [AgentSession] = []
    private var selectedSessionID: String?
    private var elapsedProvider: ((AgentSession) -> TimeInterval?) = { $0.elapsedSeconds }

    public override init() {
        super.init()
        let layout = NSScrubberFlowLayout()
        layout.itemSpacing = 6
        layout.itemSize = NSSize(width: 176, height: 30)
        scrubber.scrubberLayout = layout
        scrubber.mode = .free
        scrubber.isContinuous = false
        scrubber.itemAlignment = .leading
        scrubber.selectionBackgroundStyle = .roundedBackground
        scrubber.showsAdditionalContentIndicators = true
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.register(SessionScrubberItemView.self, forItemIdentifier: reuseIdentifier)

        let press = NSPressGestureRecognizer(target: self, action: #selector(longPressRecognized(_:)))
        press.minimumPressDuration = 0.55
        press.isEnabled = true
        scrubber.addGestureRecognizer(press)
    }

    public func configure(elapsedProvider: @escaping (AgentSession) -> TimeInterval?) {
        self.elapsedProvider = elapsedProvider
    }

    public func update(sessions newSessions: [AgentSession], selectedSessionID: String?) {
        let oldSessions = sessions
        sessions = newSessions
        self.selectedSessionID = selectedSessionID

        let oldIDs = oldSessions.map(\.id)
        let newIDs = newSessions.map(\.id)
        if oldIDs == newIDs {
            scrubber.reloadItems(at: IndexSet(newSessions.indices))
        } else if Set(oldIDs) == Set(newIDs) {
            scrubber.reloadData()
        } else {
            let removed = IndexSet(oldSessions.enumerated().compactMap { newIDs.contains($0.element.id) ? nil : $0.offset })
            let inserted = IndexSet(newSessions.enumerated().compactMap { oldIDs.contains($0.element.id) ? nil : $0.offset })
            scrubber.performSequentialBatchUpdates {
                if !removed.isEmpty { scrubber.removeItems(at: removed) }
                if !inserted.isEmpty { scrubber.insertItems(at: inserted) }
                let commonIndexes = newSessions.indices.filter { index in
                    index < oldSessions.count && oldSessions[index].id == newSessions[index].id
                }
                if !commonIndexes.isEmpty { scrubber.reloadItems(at: IndexSet(commonIndexes)) }
            }
        }

        if let selectedSessionID, let index = newSessions.firstIndex(where: { $0.id == selectedSessionID }) {
            scrubber.selectedIndex = index
        } else {
            scrubber.selectedIndex = -1
        }
    }

    public func refreshVisibleItems() {
        guard scrubber.numberOfItems > 0 else { return }
        for index in 0..<scrubber.numberOfItems {
            guard let view = scrubber.itemViewForItem(at: index) as? SessionScrubberItemView,
                  sessions.indices.contains(index) else { continue }
            let session = sessions[index]
            view.update(session: session, displayElapsedSeconds: elapsedProvider(session))
        }
    }

    public func numberOfItems(for scrubber: NSScrubber) -> Int {
        sessions.count
    }

    public func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        let view = scrubber.makeItem(withIdentifier: reuseIdentifier, owner: nil) as? SessionScrubberItemView ?? SessionScrubberItemView(frame: .zero)
        let session = sessions[index]
        view.update(session: session, displayElapsedSeconds: elapsedProvider(session))
        return view
    }

    public func scrubber(_ scrubber: NSScrubber, didSelectItemAt index: Int) {
        guard sessions.indices.contains(index) else { return }
        onSessionSelected?(sessions[index].id)
    }

    @objc private func longPressRecognized(_ recognizer: NSPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        let index = scrubber.highlightedIndex >= 0 ? scrubber.highlightedIndex : scrubber.selectedIndex
        guard sessions.indices.contains(index) else { return }
        onSessionLongPressed?(sessions[index].id)
    }
}
