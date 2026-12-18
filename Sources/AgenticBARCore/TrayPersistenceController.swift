import AppKit

public enum TrayReassertionTrigger: String, Equatable, CaseIterable {
    case launch
    case frontmostApplicationDidChange
    case macDidWake
    case screenDidUnlock
    case controlStripDidExpand
    case controlStripDidCollapse
    case controlStripPresentationDidChange
    case expandedModalDidClose
    case heartbeat
}

private extension TrayReassertionTrigger {
    /// The OS often replaces Control Strip contents shortly after delivering
    /// the transition notification. Re-assert once immediately and once after
    /// the transition has settled, matching the delayed recovery used by
    /// persistent Touch Bar utilities.
    var needsSettledReassert: Bool {
        switch self {
        case .frontmostApplicationDidChange,
             .macDidWake,
             .screenDidUnlock,
             .controlStripDidExpand,
             .controlStripDidCollapse,
             .controlStripPresentationDidChange,
             .expandedModalDidClose:
            return true
        case .launch, .heartbeat:
            return false
        }
    }
}

/// Pure trigger policy. Every system transition that can make ControlStrip
/// forget a tray item is worth an idempotent re-assert; heartbeat is included
/// because macOS does not publish a public mini-strip expand/collapse event.
public enum TrayReassertionPlanner {
    public static func shouldReassert(for trigger: TrayReassertionTrigger, isEnabled: Bool) -> Bool {
        guard isEnabled else { return false }
        return true
    }

    public static func transitionTrigger(
        from oldMode: TouchBarPresentationMode,
        to newMode: TouchBarPresentationMode
    ) -> TrayReassertionTrigger? {
        guard oldMode != newMode else { return nil }
        if !oldMode.isExpandedControlStrip && newMode.isExpandedControlStrip {
            return .controlStripDidExpand
        }
        if oldMode.isExpandedControlStrip && !newMode.isExpandedControlStrip {
            return .controlStripDidCollapse
        }
        return .controlStripPresentationDidChange
    }
}

/// Keeps the private system-tray registration alive. MTMR re-asserts after
/// presentation changes and ClaudeBar/Pock use app-switch and unlock hooks;
/// AgenticBAR combines those hooks with a cheap heartbeat because macOS 15
/// can silently drop tray presence without delivering a public notification.
public final class TrayPersistenceController: NSObject {
    public var isEnabled = true

    private let reassert: (TrayReassertionTrigger) -> Void
    private let presentationModeReader: () -> TouchBarPresentationMode
    private let heartbeatInterval: TimeInterval

    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var heartbeatTimer: Timer?
    private var settledReassertWorkItem: DispatchWorkItem?
    private var lastPresentationMode: TouchBarPresentationMode?

    public init(
        reassert: @escaping (TrayReassertionTrigger) -> Void,
        presentationModeReader: @escaping () -> TouchBarPresentationMode = {
            TouchBarPresentationModeReader.current
        },
        heartbeatInterval: TimeInterval = 2.0
    ) {
        self.reassert = reassert
        self.presentationModeReader = presentationModeReader
        self.heartbeatInterval = max(1.0, heartbeatInterval)
    }

    public func start() {
        stop()
        lastPresentationMode = presentationModeReader()

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didWakeNotification] {
            let observer = workspaceCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                if name == NSWorkspace.didActivateApplicationNotification {
                    self?.frontmostApplicationDidChange()
                } else {
                    self?.macDidWake()
                }
            }
            workspaceObservers.append(observer)
        }

        let unlockObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.screenDidUnlock()
        }
        distributedObservers.append(unlockObserver)

        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: heartbeatInterval, repeats: true) { [weak self] _ in
            self?.samplePresentationMode()
        }
        handle(.launch)
    }

    public func stop() {
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        for observer in distributedObservers {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        distributedObservers.removeAll()

        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        settledReassertWorkItem?.cancel()
        settledReassertWorkItem = nil
        lastPresentationMode = nil
    }

    public func frontmostApplicationDidChange() {
        handle(.frontmostApplicationDidChange)
    }

    public func macDidWake() {
        handle(.macDidWake)
    }

    public func screenDidUnlock() {
        handle(.screenDidUnlock)
    }

    public func controlStripDidExpand() {
        handle(.controlStripDidExpand)
    }

    public func controlStripDidCollapse() {
        handle(.controlStripDidCollapse)
    }

    public func expandedModalDidClose() {
        handle(.expandedModalDidClose)
    }

    public func handle(_ trigger: TrayReassertionTrigger) {
        guard TrayReassertionPlanner.shouldReassert(for: trigger, isEnabled: isEnabled) else { return }
        reassert(trigger)
        if trigger.needsSettledReassert {
            settledReassertWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                guard let self, self.isEnabled else { return }
                self.reassert(trigger)
            }
            settledReassertWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
        }
    }

    private func samplePresentationMode() {
        let mode = presentationModeReader()
        if let lastPresentationMode,
           let transition = TrayReassertionPlanner.transitionTrigger(from: lastPresentationMode, to: mode) {
            handle(transition)
        } else {
            handle(.heartbeat)
        }
        lastPresentationMode = mode
    }

    deinit {
        stop()
    }
}
