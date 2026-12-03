import AppKit

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let configStore = ConfigStore()
    private let completionStatsStore = CompletionStatsStore()
    private let workingTimeStore = WorkingTimeStore()
    private lazy var sources: [SessionSource] = [DevinTerminalSessionSource()]
    private lazy var touchBarController = TouchBarController()
    private var monitor: SessionMonitor?
    private var tracker = SessionTracker()
    private var runtimeTracker = SessionRuntimeTracker()
    private var lastSavedClockValues: [String: TimeInterval] = [:]
    private var lastStatsLogFingerprint = ""
    private var config = AgenticBarConfig.default.normalized()

    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var openTouchBarMenuItem: NSMenuItem?
    private var pauseMenuItem: NSMenuItem?
    private var launchAtLoginMenuItem: NSMenuItem?
    private var trayPersistenceController: TrayPersistenceController?
    private var hotKeyController: GlobalHotKeyController?
    private var settingsWindowController: SettingsWindowController?
    private var menuFingerprint = ""
    private var isPaused = false
    private var permissionMessage: String?
    private var accessibilityTrusted = true
    private var persistedCompletionEventCount = 0

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        print("AgenticBAR started")
        print("System-tray Touch Bar API: \(SystemModalTouchBar.isSupported ? "supported" : "unsupported")")
        fflush(stdout)

        config = configStore.load()
        let storedCompletions = completionStatsStore.load()
        tracker = SessionTracker(completionEvents: storedCompletions)
        persistedCompletionEventCount = tracker.completionEventCount
        lastSavedClockValues = workingTimeStore.load()
        runtimeTracker = SessionRuntimeTracker(
            savedClocks: lastSavedClockValues,
            completedProcessKeys: Set(storedCompletions.map(\.sessionID))
        )
        setUpTouchBarCallbacks()
        setUpMenuBarItem()
        _ = touchBarController.setEnabled(true)
        setUpTrayPersistence()
        setUpGlobalHotKey()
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
        workingTimeStore.save(lastSavedClockValues)
        monitor?.stop()
        trayPersistenceController?.stop()
        hotKeyController?.stop()
        touchBarController.shutdown()
        print("AgenticBAR stopped")
        fflush(stdout)
    }

    private func setUpTouchBarCallbacks() {
        touchBarController.onSessionActivate = { [weak self] sessionID in
            guard let self, let session = self.tracker.session(id: sessionID) else { return }
            if self.tracker.focusedSessionID != sessionID {
                self.tracker.tap(sessionID: sessionID)
            }
            self.refreshTouchBar()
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
        touchBarController.onExpandedBarClosed = { [weak self] in
            self?.trayPersistenceController?.expandedModalDidClose()
        }
    }

    private func setUpTrayPersistence() {
        let controller = TrayPersistenceController(reassert: { [weak self] _ in
            self?.touchBarController.reassertTray()
        })
        controller.isEnabled = !isPaused
        controller.start()
        trayPersistenceController = controller
    }

    private func setUpGlobalHotKey() {
        guard let hotKey = GlobalHotKey.parse(config.openTouchBarHotKey) else { return }
        let controller = GlobalHotKeyController(hotKey: hotKey)
        controller.onHotKey = { [weak self] in
            DispatchQueue.main.async {
                self?.openOnTouchBar()
            }
        }
        if controller.start() {
            hotKeyController = controller
        } else {
            NSLog("AgenticBAR: could not register \(hotKey.canonicalString) as the Touch Bar hotkey")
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
        let now = Date()
        let devinSource = sources.compactMap { $0 as? DevinTerminalSessionSource }.first
        let runtimeUpdate = runtimeTracker.update(
            sessions: sessions,
            liveProcessKeys: devinSource?.lastInteractiveProcessKeys,
            now: now
        )
        for completion in runtimeUpdate.newCompletions {
            tracker.recordCompletion(completion)
        }
        persistWorkingClocksIfNeeded(runtimeUpdate.clockValues)
        tracker.update(runtimeUpdate.sessions, now: now)
        if tracker.completionEventCount != persistedCompletionEventCount {
            completionStatsStore.save(tracker.completionEvents)
            persistedCompletionEventCount = tracker.completionEventCount
        }
        permissionMessage = errors.first.map(Self.userFacingErrorMessage(for:))
        refreshTouchBar()
        updateMenuState()
    }

    /// Writes active-time clocks at most once they have meaningfully changed.
    /// The file contains only opaque pid+tty keys and second counts.
    private func persistWorkingClocksIfNeeded(_ values: [String: TimeInterval]) {
        guard values.keys != lastSavedClockValues.keys || values.contains(where: { key, value in
            abs((lastSavedClockValues[key] ?? 0) - value) >= 10
        }) else { return }
        lastSavedClockValues = values
        workingTimeStore.save(values)
    }

    /// One log line per stats change, with counts, time source vocabulary and
    /// context numbers only — never task names or terminal-buffer text.
    private func logStatsIfChanged(stats: SessionStatsSummary, sessions: [AgentSession]) {
        let sources = Set(sessions.map(\.timeSource.rawValue)).sorted().joined(separator: ",")
        // Whole minutes in the fingerprint: the working clock ticks every
        // second, and "once per change" must not mean a log line per poll.
        let activeSecondsInt = Int(stats.totalActiveSeconds.rounded(.down))
        let activeMinutesInt = activeSecondsInt / 60
        let numericParts = [
            stats.running, stats.waiting, stats.doneToday, activeMinutesInt,
            stats.contextTokensUsed ?? -1, stats.contextTokenLimit ?? -1, stats.contextUsagePercent ?? -1
        ].map(String.init).joined(separator: "|")
        let modelPart = stats.modelName ?? ""
        let modePart = stats.permissionMode ?? ""
        let fingerprint = numericParts + "|" + sources + "|" + modelPart + "|" + modePart
        guard fingerprint != lastStatsLogFingerprint else { return }
        lastStatsLogFingerprint = fingerprint

        var context = "unknown"
        if let used = stats.contextTokensUsed,
           let limit = stats.contextTokenLimit,
           let percent = stats.contextUsagePercent {
            context = "\(used)/\(limit) tokens \(percent)%"
        }
        let logModel = stats.modelName ?? "unknown"
        let logMode = stats.permissionMode ?? "unknown"
        AgenticBarLog.stats.info(
            "stats running=\(stats.running) waiting=\(stats.waiting) done=\(stats.doneToday) activeSeconds=\(activeSecondsInt) timeSource=\(sources, privacy: .public) context=\(context, privacy: .public) model=\(logModel, privacy: .public) mode=\(logMode, privacy: .public)"
        )
    }

    private func refreshTouchBar() {
        guard !isPaused else {
            _ = touchBarController.setEnabled(false)
            return
        }
        _ = touchBarController.setEnabled(true)

        let selectedSession = tracker.focusedSession
        let selectedApproval = tracker.approvalSession
        let stats = SessionStatsPlanner.summary(
            sessions: tracker.sessions,
            completions: tracker.completionEvents,
            selectedSession: selectedSession,
            now: Date()
        )
        logStatsIfChanged(stats: stats, sessions: tracker.sessions)
        touchBarController.show(TouchBarController.Input(
            sessions: tracker.sessions,
            selectedSessionID: tracker.focusedSessionID,
            approvalSession: selectedApproval,
            stats: stats,
            status: expandedStatus(),
            autoCloseSeconds: config.expandedAutoCloseSeconds,
            completionEventCount: tracker.completionEventCount,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !config.animationsEnabled
        ))
    }

    private func expandedStatus() -> ExpandedContentStatus {
        if let permissionMessage {
            return .error(permissionMessage)
        }
        if !tracker.sessions.isEmpty {
            return .sessions
        }
        let devinSource = sources.compactMap { $0 as? DevinTerminalSessionSource }.first
        if devinSource?.lastScanHadInteractiveProcess == false {
            return .devinNotFound
        }
        return .empty
    }

    private func setUpMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        updateMenuState()
    }

    private func menuSymbolName() -> String {
        if permissionMessage != nil { return "xmark.octagon" }
        if tracker.sessions.contains(where: { $0.state == .waitingApproval }) { return "exclamationmark.triangle" }
        if tracker.sessions.contains(where: { $0.state == .working }) { return "waveform" }
        return "circle.hexagongrid"
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let statusTitle: String
        if isPaused {
            statusTitle = "AgenticBAR paused"
        } else if !accessibilityTrusted {
            statusTitle = "Accessibility permission needed"
        } else if let permissionMessage {
            statusTitle = permissionMessage
        } else if tracker.sessions.isEmpty {
            statusTitle = "Watching for Devin sessions"
        } else {
            statusTitle = tracker.sessions.count == 1 ? "1 Devin session" : "\(tracker.sessions.count) Devin sessions"
        }
        let status = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        let stats = SessionStatsPlanner.summary(
            sessions: tracker.sessions,
            completions: tracker.completionEvents,
            selectedSession: tracker.focusedSession,
            now: Date()
        )
        let statsItem = NSMenuItem(title: TouchBarAppearancePlanner.statsText(summary: stats), action: nil, keyEquivalent: "")
        statsItem.isEnabled = false
        menu.addItem(statsItem)
        menu.addItem(.separator())

        for session in tracker.sessions.prefix(5) {
            let title = "\(TouchBarAppearancePlanner.longStateName(for: session.state)) — \(session.taskName) · \(TouchBarAppearancePlanner.compactElapsed(session.elapsedSeconds))"
            let item = NSMenuItem(title: title, action: #selector(sessionMenuItemClicked(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = session.id
            menu.addItem(item)
        }
        if !tracker.sessions.isEmpty { menu.addItem(.separator()) }

        let openTouchBar = NSMenuItem(title: "Open on Touch Bar", action: #selector(openOnTouchBar), keyEquivalent: "")
        openTouchBar.target = self
        menu.addItem(openTouchBar)

        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let about = NSMenuItem(title: "About AgenticBAR", action: #selector(openAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(.separator())

        let pause = NSMenuItem(title: isPaused ? "Resume" : "Pause", action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        menu.addItem(pause)

        let launch = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launch.target = self
        launch.state = LoginItemController.isEnabled ? .on : .off
        menu.addItem(launch)

        let openConfig = NSMenuItem(title: "Open Config Folder", action: #selector(openConfigFolder), keyEquivalent: "")
        openConfig.target = self
        menu.addItem(openConfig)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit AgenticBAR", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        statusItem?.menu = menu
    }

    private func updateMenuState() {
        if let image = NSImage(systemSymbolName: menuSymbolName(), accessibilityDescription: "AgenticBAR") {
            image.isTemplate = true
            statusItem?.button?.image = image
        }
        let stats = SessionStatsPlanner.summary(
            sessions: tracker.sessions,
            completions: tracker.completionEvents,
            selectedSession: tracker.focusedSession,
            now: Date()
        )
        let fingerprint = [
            isPaused ? "paused" : "running",
            accessibilityTrusted ? "trusted" : "untrusted",
            permissionMessage ?? "ok",
            menuSymbolName(),
            TouchBarAppearancePlanner.statsText(summary: stats),
            tracker.sessions.map { "\($0.id)|\($0.taskName)|\($0.state.rawValue)|\(TouchBarAppearancePlanner.compactElapsed($0.elapsedSeconds))" }.joined(separator: ";"),
            LoginItemController.isEnabled ? "login" : "nologin"
        ].joined(separator: "|")
        if fingerprint != menuFingerprint {
            menuFingerprint = fingerprint
            rebuildMenu()
        }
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

    @objc private func openOnTouchBar() {
        guard !isPaused else { return }
        _ = touchBarController.setEnabled(true)
        touchBarController.expandExpandedBar()
    }

    @objc private func sessionMenuItemClicked(_ sender: NSMenuItem) {
        guard let sessionID = sender.representedObject as? String,
              let session = tracker.session(id: sessionID) else { return }
        performOnSource(for: session) { source in
            try source.activate(session: session)
        }
    }

    @objc private func openSettings() {
        let controller = SettingsWindowController(
            config: config,
            launchAtLogin: LoginItemController.isEnabled
        ) { [weak self] newConfig, launchAtLogin in
            guard let self else { return }
            self.config = newConfig.normalized()
            self.configStore.save(self.config)
            do { try LoginItemController.setEnabled(launchAtLogin) } catch {
                NSLog("AgenticBAR: launch-at-login change failed — \(error.localizedDescription)")
            }
            self.refreshTouchBar()
            self.updateMenuState()
        }
        settingsWindowController = controller
        controller.present()
    }

    @objc private func openAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func togglePause() {
        isPaused.toggle()
        trayPersistenceController?.isEnabled = !isPaused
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
