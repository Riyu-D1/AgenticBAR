import AppKit

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let configStore = ConfigStore()
    private lazy var sources: [SessionSource] = [DevinTerminalSessionSource()]
    private lazy var touchBarController = TouchBarController()
    private var monitor: SessionMonitor?
    private var tracker = SessionTracker()
    private var config = AgenticBarConfig.default.normalized()

    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var pauseMenuItem: NSMenuItem?
    private var launchAtLoginMenuItem: NSMenuItem?
    private var isPaused = false
    private var permissionMessage: String?
    private var accessibilityTrusted = true

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        print("AgenticBAR started")
        print("System-modal Touch Bar API: \(SystemModalTouchBar.isSupported ? "supported" : "unsupported")")
        fflush(stdout)

        config = configStore.load()
        setUpTouchBarCallbacks()
        setUpMenuBarItem()
        accessibilityTrusted = KeySender.ensureTrusted()

        let monitor = SessionMonitor(
            sources: sources,
            pollIntervalSeconds: config.pollIntervalSeconds
        )
        monitor.onUpdate = { [weak self] sessions, errors in
            self?.handlePollUpdate(sessions: sessions, errors: errors)
        }
        self.monitor = monitor
        monitor.start()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
        touchBarController.dismiss()
        print("AgenticBAR stopped")
        fflush(stdout)
    }

    private func setUpTouchBarCallbacks() {
        touchBarController.onEscape = {
            KeySender.tap(KeySender.escape)
        }
        touchBarController.onSystemControl = { control in
            MediaKeySender.send(control)
        }
        touchBarController.onSessionTap = { [weak self] sessionID in
            guard let self else { return }
            self.tracker.tap(sessionID: sessionID)
            self.refreshTouchBar()
        }
        touchBarController.onSessionLongPress = { [weak self] sessionID in
            guard let self, let session = self.tracker.session(id: sessionID) else { return }
            self.performOnSource(for: session) { source in
                try source.activate(session: session)
            }
        }
        touchBarController.onApproval = { [weak self] action in
            guard let self, let target = self.tracker.approvalSession else { return }
            self.performOnSource(for: target) { source in
                try source.sendApproval(action, to: target)
            }
        }
    }

    private func performOnSource(for session: AgentSession,
                                 operation: @escaping (SessionSource) throws -> Void) {
        guard let source = sources.first(where: { $0.sourceName == session.sourceName }) else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try operation(source)
            } catch {
                NSLog("AgenticBAR: session action failed — \(error.localizedDescription)")
            }
        }
    }

    private func handlePollUpdate(sessions: [AgentSession], errors: [String]) {
        accessibilityTrusted = KeySender.isTrusted()
        tracker.update(sessions)
        permissionMessage = errors.first.map(Self.userFacingErrorMessage(for:))
        refreshTouchBar()
        updateMenuState()
    }

    private func refreshTouchBar() {
        guard !isPaused, !tracker.sessions.isEmpty else {
            touchBarController.dismiss()
            return
        }
        touchBarController.show(TouchBarController.Input(
            sessions: tracker.sessions,
            focusedSessionID: tracker.focusedSessionID,
            approvalSession: tracker.approvalSession,
            pinnedControls: config.rightSideControls,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        ))
    }

    private func setUpMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.title = "A"

        let menu = NSMenu()
        let status = NSMenuItem(title: "Starting…", action: nil, keyEquivalent: "")
        statusMenuItem = status
        menu.addItem(status)
        menu.addItem(.separator())

        let pause = NSMenuItem(title: "Pause", action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        pauseMenuItem = pause
        menu.addItem(pause)

        let launch = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launch.target = self
        launchAtLoginMenuItem = launch
        menu.addItem(launch)

        menu.addItem(.separator())
        let openConfig = NSMenuItem(title: "Open Config Folder", action: #selector(openConfigFolder), keyEquivalent: "")
        openConfig.target = self
        menu.addItem(openConfig)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit AgenticBAR", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
        updateMenuState()
    }

    private func updateMenuState() {
        let sessionCount = tracker.sessions.count
        if isPaused {
            statusMenuItem?.title = "AgenticBAR paused"
        } else if !accessibilityTrusted {
            statusMenuItem?.title = "Accessibility permission needed"
        } else if let permissionMessage {
            statusMenuItem?.title = permissionMessage
        } else if sessionCount == 0 {
            statusMenuItem?.title = "Watching for Devin sessions"
        } else {
            statusMenuItem?.title = sessionCount == 1 ? "1 Devin session" : "\(sessionCount) Devin sessions"
        }
        pauseMenuItem?.title = isPaused ? "Resume" : "Pause"
        launchAtLoginMenuItem?.state = LoginItemController.isEnabled ? .on : .off
    }

    private static func userFacingErrorMessage(for error: String) -> String {
        let lowercased = error.lowercased()
        if lowercased.contains("not authorized") || lowercased.contains("apple events") {
            return "Terminal Automation permission needed"
        }
        if lowercased.contains("timed out") {
            return "Terminal is not responding"
        }
        return "Session detection error"
    }

    @objc private func togglePause() {
        isPaused.toggle()
        refreshTouchBar()
        updateMenuState()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try LoginItemController.setEnabled(!LoginItemController.isEnabled)
        } catch {
            NSLog("AgenticBAR: launch-at-login change failed — \(error.localizedDescription)")
        }
        updateMenuState()
    }

    @objc private func openConfigFolder() {
        NSWorkspace.shared.open(configStore.fileURL.deletingLastPathComponent())
    }
}
