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

/// The content view for one native scrubber item. Title and elapsed time share
/// one line: the elapsed time is measured first and kept intact, while the
/// title receives the remaining width and truncates. Splitting the row this
/// way avoids the vertical overprinting that stacked 30 pt rows produced on
/// the physical Touch Bar.
public final class SessionScrubberItemView: NSScrubberItemView {
    let symbolView = NSImageView()
    let titleLabel = NSTextField(labelWithString: "")
    let timeLabel = NSTextField(labelWithString: "")

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6

        symbolView.imageScaling = .scaleProportionallyDown
        addSubview(symbolView)

        titleLabel.font = TouchBarSymbolFactory.roundedFont(size: 11.5, weight: .medium)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.maximumNumberOfLines = 1
        addSubview(titleLabel)

        timeLabel.font = TouchBarSymbolFactory.roundedFont(size: 10.5, weight: .medium)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.lineBreakMode = .byTruncatingTail
        timeLabel.maximumNumberOfLines = 1
        timeLabel.alignment = .right
        addSubview(timeLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let font = timeLabel.font ?? TouchBarSymbolFactory.roundedFont(size: 10.5, weight: .medium)
        let measuredTimeWidth = (timeLabel.stringValue as NSString).size(withAttributes: [.font: font]).width
        let rowLayout = TouchBarLayoutPlanner.sessionRowLayout(
            itemWidth: bounds.width,
            itemHeight: bounds.height,
            measuredTimeWidth: measuredTimeWidth
        )
        symbolView.frame = rowLayout.symbolFrame
        titleLabel.frame = rowLayout.titleFrame
        timeLabel.frame = rowLayout.timeFrame
    }

    public func update(session: AgentSession,
                       displayElapsedSeconds: TimeInterval?,
                       isFocused: Bool = false) {
        titleLabel.stringValue = session.taskName
        timeLabel.stringValue = TouchBarAppearancePlanner.compactElapsed(displayElapsedSeconds ?? session.elapsedSeconds)
        let progress = min(1, max(0.15, (displayElapsedSeconds ?? session.elapsedSeconds ?? 0) / 3_600))
        symbolView.image = TouchBarSymbolFactory.image(for: session.state, variableValue: progress)
        layer?.backgroundColor = NSColor.white.withAlphaComponent(isFocused ? 0.11 : 0.045).cgColor
        layer?.borderWidth = isFocused ? 1 : 0
        layer?.borderColor = NSColor.white.withAlphaComponent(isFocused ? 0.24 : 0).cgColor
        setAccessibilityLabel("\(session.taskName), \(TouchBarAppearancePlanner.longStateName(for: session.state)), \(timeLabel.stringValue)")
        needsLayout = true
    }
}

final class SessionScrubberContainerView: NSView {
    let scrubber = NSScrubber()
    let leftArrow: NSButton
    let rightArrow: NSButton
    var leadingInset: CGFloat = 0 {
        didSet { needsLayout = true }
    }
    var trailingInset: CGFloat = 0 {
        didSet { needsLayout = true }
    }
    var showsLeftArrow = false {
        didSet { needsLayout = true }
    }
    var showsRightArrow = false {
        didSet { needsLayout = true }
    }

    override init(frame frameRect: NSRect) {
        leftArrow = NSButton(
            image: NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "Show previous sessions") ?? NSImage(),
            target: nil,
            action: nil
        )
        rightArrow = NSButton(
            image: NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "Show more sessions") ?? NSImage(),
            target: nil,
            action: nil
        )
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        for button in [leftArrow, rightArrow] {
            button.imagePosition = .imageOnly
            button.isHidden = true
            addSubview(button)
        }
        addSubview(scrubber)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let arrowWidth: CGFloat = 28
        let arrowHeight: CGFloat = 28
        let arrowY = floor((bounds.height - arrowHeight) / 2)
        leftArrow.isHidden = !showsLeftArrow
        rightArrow.isHidden = !showsRightArrow
        leftArrow.frame = NSRect(x: 0, y: arrowY, width: arrowWidth, height: arrowHeight)
        rightArrow.frame = NSRect(x: max(0, bounds.width - arrowWidth), y: arrowY, width: arrowWidth, height: arrowHeight)
        scrubber.frame = NSRect(
            x: leadingInset,
            y: 0,
            width: max(0, bounds.width - leadingInset - trailingInset),
            height: bounds.height
        )
    }
}

/// Owns scrubber data. NSScrubber selection is deliberately ephemeral: the
/// session that happens to be focused is drawn by the item view instead of
/// being left in selectedIndex, because tapping an already-selected scrubber
/// row is not a selection change and therefore does not reliably produce the
/// delegate callback on the physical Touch Bar.
public final class SessionScrubberController: NSObject, NSScrubberDataSource, NSScrubberDelegate {
    public var onSessionSelected: ((String) -> Void)?

    let containerView = SessionScrubberContainerView()
    public var scrubber: NSScrubber { containerView.scrubber }
    private let reuseIdentifier = NSUserInterfaceItemIdentifier("dev.agenticbar.session")
    private var sessions: [AgentSession] = []
    private var selectedSessionID: String?
    private var elapsedProvider: ((AgentSession) -> TimeInterval?) = { $0.elapsedSeconds }
    private var preferredWidthConstraint: NSLayoutConstraint?
    private var preferredHeightConstraint: NSLayoutConstraint?
    private var visibleRange = NSRange(location: 0, length: 0)
    private var preferredWidth: CGFloat = 0
    private var flowLayout: NSScrubberFlowLayout?

    public override init() {
        super.init()
        let layout = NSScrubberFlowLayout()
        layout.itemSpacing = TouchBarLayoutPlanner.sessionRowSpacing
        layout.itemSize = NSSize(
            width: TouchBarLayoutPlanner.sessionRowWidth,
            height: TouchBarLayoutPlanner.sessionRowHeight
        )
        flowLayout = layout
        scrubber.scrubberLayout = layout
        scrubber.mode = .free
        scrubber.isContinuous = false
        scrubber.itemAlignment = .leading
        scrubber.selectionBackgroundStyle = .roundedBackground
        scrubber.showsAdditionalContentIndicators = true
        scrubber.wantsLayer = true
        scrubber.layer?.masksToBounds = true
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.register(SessionScrubberItemView.self, forItemIdentifier: reuseIdentifier)
        containerView.leftArrow.target = self
        containerView.leftArrow.action = #selector(pageLeft)
        containerView.leftArrow.setAccessibilityLabel("Show previous sessions")
        containerView.rightArrow.target = self
        containerView.rightArrow.action = #selector(pageRight)
        containerView.rightArrow.setAccessibilityLabel("Show more sessions")
    }

    public func configure(elapsedProvider: @escaping (AgentSession) -> TimeInterval?) {
        self.elapsedProvider = elapsedProvider
    }

    /// Reuses one pair of width/height constraints for the scrubber's whole
    /// lifetime. Re-presenting the modal bar can therefore never accumulate
    /// conflicting width constraints on this persistent view.
    public func setPreferredWidth(_ width: CGFloat) {
        preferredWidth = width
        updateArrowInsets()
        if preferredWidthConstraint == nil {
            let widthConstraint = containerView.widthAnchor.constraint(equalToConstant: width)
            widthConstraint.isActive = true
            preferredWidthConstraint = widthConstraint
        } else {
            preferredWidthConstraint?.constant = width
        }

        if preferredHeightConstraint == nil {
            let heightConstraint = containerView.heightAnchor.constraint(equalToConstant: TouchBarLayoutPlanner.sessionRowHeight)
            heightConstraint.isActive = true
            preferredHeightConstraint = heightConstraint
        }
    }

    public func update(sessions newSessions: [AgentSession], selectedSessionID: String?) {
        let oldIDs = sessions.map(\.id)
        sessions = newSessions
        self.selectedSessionID = selectedSessionID

        if oldIDs == newSessions.map(\.id) {
            scrubber.reloadItems(at: IndexSet(newSessions.indices))
        } else {
            // Structural reordering in a small Touch Bar scrubber is rare and
            // correctness matters more than preserving partial reuse. A full
            // reload avoids stale reused content or index corruption when
            // multiple rows are inserted/removed in one poll.
            scrubber.reloadData()
        }

        // Selection is a transient tap affordance only. Leaving a row selected
        // makes a later physical tap on that same row a no-op selection change.
        scrubber.selectedIndex = -1
        if oldIDs != newSessions.map(\.id) {
            visibleRange = NSRange(location: 0, length: 0)
        }
        updateArrowInsets()
    }

    public func refreshVisibleItems() {
        guard scrubber.numberOfItems > 0 else { return }
        for index in 0..<scrubber.numberOfItems {
            guard let view = scrubber.itemViewForItem(at: index) as? SessionScrubberItemView,
                  sessions.indices.contains(index) else { continue }
            let session = sessions[index]
            view.update(
                session: session,
                displayElapsedSeconds: elapsedProvider(session),
                isFocused: session.id == selectedSessionID
            )
        }
    }

    public func numberOfItems(for scrubber: NSScrubber) -> Int {
        sessions.count
    }

    public func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        let view = scrubber.makeItem(withIdentifier: reuseIdentifier, owner: nil) as? SessionScrubberItemView ?? SessionScrubberItemView(frame: .zero)
        let session = sessions[index]
        view.update(
            session: session,
            displayElapsedSeconds: elapsedProvider(session),
            isFocused: session.id == selectedSessionID
        )
        return view
    }

    public func scrubber(_ scrubber: NSScrubber, didChangeVisibleRange visibleRange: NSRange) {
        self.visibleRange = visibleRange
        updateArrowInsets()
    }

    @objc private func pageRight() {
        page(by: 1)
    }

    @objc private func pageLeft() {
        page(by: -1)
    }

    private func page(by direction: Int) {
        guard !sessions.isEmpty else { return }
        let viewportWidth = max(0, preferredWidth - containerView.leadingInset - containerView.trailingInset)
        let rowWidth = flowLayout?.itemSize.width ?? TouchBarLayoutPlanner.sessionRowWidth
        let capacity = max(1, TouchBarLayoutPlanner.fullyVisibleSessionRowCount(in: viewportWidth, rowWidth: rowWidth))
        let maxLeadingIndex = max(0, sessions.count - capacity)
        let target = min(maxLeadingIndex, max(0, visibleRange.location + direction))
        guard target != visibleRange.location else { return }
        if target == maxLeadingIndex, direction > 0 {
            scrubber.animator().scrollItem(at: sessions.count - 1, to: .trailing)
        } else {
            scrubber.animator().scrollItem(at: target, to: .leading)
        }
    }

    private func updateArrowInsets() {
        let contentWidth = TouchBarLayoutPlanner.sessionRowsContentWidth(count: sessions.count)
        guard preferredWidth > 0, contentWidth > preferredWidth else {
            containerView.leadingInset = 0
            containerView.trailingInset = 0
            containerView.showsLeftArrow = false
            containerView.showsRightArrow = false
            updateFittedRowWidth(viewportWidth: preferredWidth)
            return
        }
        // Keep both edge lanes reserved for the lifetime of an overflowed
        // scrubber. The viewport width therefore cannot change while paging,
        // which would otherwise reclip the last row as its trailing arrow hid.
        containerView.leadingInset = 28
        containerView.trailingInset = 28
        let viewportWidth = max(0, preferredWidth - 56)
        updateFittedRowWidth(viewportWidth: viewportWidth)
        let rowWidth = flowLayout?.itemSize.width ?? TouchBarLayoutPlanner.sessionRowWidth
        let capacity = max(1, TouchBarLayoutPlanner.fullyVisibleSessionRowCount(in: viewportWidth, rowWidth: rowWidth))
        let maxLeadingIndex = max(0, sessions.count - capacity)
        containerView.showsLeftArrow = visibleRange.location > 0
        containerView.showsRightArrow = visibleRange.location < maxLeadingIndex
    }

    private func updateFittedRowWidth(viewportWidth: CGFloat) {
        guard let flowLayout else { return }
        let width = TouchBarLayoutPlanner.fittedSessionRowWidth(
            availableWidth: viewportWidth,
            sessionCount: sessions.count
        )
        let size = NSSize(width: width, height: TouchBarLayoutPlanner.sessionRowHeight)
        if flowLayout.itemSize != size {
            flowLayout.itemSize = size
            flowLayout.invalidateLayout()
        }
    }

    public func scrubber(_ scrubber: NSScrubber, didSelectItemAt index: Int) {
        guard sessions.indices.contains(index) else { return }
        scrubber.selectedIndex = -1
        onSessionSelected?(sessions[index].id)
    }
}
