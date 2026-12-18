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
    private var trayPersistenceController: TrayPersistenceController?
    private var hotKeyController: GlobalHotKeyController?
    private var settingsWindowController: SettingsWindowController?
    private var menuFingerprint = ""
    private var menuImageState = ""
    private var isPaused = false
    private var permissionMessage: String?
    private var accessibilityTrusted = true
    private var persistedCompletionEventCount = 0
    private var touchBarAvailability: TouchBarAvailability = .available
    private var devinCLIInstalled = false

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        touchBarAvailability = TouchBarAvailability.resolve(
            hardwarePresent: TouchBarHardware.isPresent(),
            systemSupported: SystemModalTouchBar.isSupported
        )
        devinCLIInstalled = DevinCLI.isInstalled()
        print("AgenticBAR started")
        print("Touch Bar: \(touchBarAvailability)")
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
        accessibilityTrusted = KeySender.isTrusted()
        setUpTouchBarCallbacks()
        setUpMenuBarItem()
        syncTouchBarEnabled()
        setUpTrayPersistence()
        setUpGlobalHotKey()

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
            self.activate(session)
        }
        touchBarController.onApproval = { [weak self] action in
            guard let self, let target = self.tracker.approvalSession else { return }
            self.sendApproval(action, to: target)
        }
        touchBarController.onExpandedBarClosed = { [weak self] in
            self?.trayPersistenceController?.expandedModalDidClose()
        }
    }

    private func setUpTrayPersistence() {
        let controller = TrayPersistenceController(reassert: { [weak self] _ in
            guard self?.touchBarAvailability.canPresent == true else { return }
            self?.touchBarController.reassertTray()
        })
        controller.isEnabled = !isPaused && touchBarAvailability.canPresent
        controller.start()
        trayPersistenceController = controller
    }

    private func setUpGlobalHotKey() {
        hotKeyController?.stop()
        hotKeyController = nil
        guard touchBarAvailability.canPresent else { return }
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

    private func activate(_ session: AgentSession) {
        performOnSource(for: session) { source in
            try source.activate(session: session)
        }
    }

    private func sendApproval(_ action: ApprovalAction, to session: AgentSession) {
        if !KeySender.isTrusted() {
            accessibilityTrusted = KeySender.ensureTrusted()
            updateMenuState()
            guard accessibilityTrusted else { return }
        }
        performOnSource(for: session) { source in
            try source.sendApproval(action, to: session)
        }
    }

    private func handlePollUpdate(sessions: [AgentSession], errors: [String]) {
        accessibilityTrusted = KeySender.isTrusted()
        devinCLIInstalled = DevinCLI.isInstalled()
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

    private func syncTouchBarEnabled() {
        let enabled = !isPaused && touchBarAvailability.canPresent
        _ = touchBarController.setEnabled(enabled)
        trayPersistenceController?.isEnabled = enabled
    }

    private func refreshTouchBar() {
        syncTouchBarEnabled()
        guard !isPaused, touchBarAvailability.canPresent else { return }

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
        if devinSource?.lastScanHadInteractiveProcess == true {
            return .empty
        }
        if !devinCLIInstalled {
            return .devinNotInstalled
        }
        return .devinNotFound
    }

    private func shellSnapshot() -> ShellSnapshot {
        let devinSource = sources.compactMap { $0 as? DevinTerminalSessionSource }.first
        return ShellSnapshot(
            isPaused: isPaused,
            accessibilityTrusted: accessibilityTrusted,
            permissionMessage: permissionMessage,
            sessionCount: tracker.sessions.count,
            devinCLIInstalled: devinCLIInstalled,
            devinProcessSeen: devinSource?.lastScanHadInteractiveProcess == true,
            touchBar: touchBarAvailability
        )
    }

    private func setUpMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        updateMenuState()
    }

    private func rebuildMenu() {
        let snapshot = shellSnapshot()
        let menu = NSMenu()
        let status = NSMenuItem(title: ShellCopy.statusTitle(for: snapshot), action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        if let detail = ShellCopy.touchBarDetail(for: snapshot) {
            let detailItem = NSMenuItem(title: detail, action: nil, keyEquivalent: "")
            detailItem.isEnabled = false
            menu.addItem(detailItem)
        }
        if ShellCopy.showsAccessibilityAction(for: snapshot) {
            let allow = NSMenuItem(
                title: "Enable approval keys…",
                action: #selector(requestAccessibility),
                keyEquivalent: ""
            )
            allow.target = self
            menu.addItem(allow)
        }

        let stats = SessionStatsPlanner.summary(
            sessions: tracker.sessions,
            completions: tracker.completionEvents,
            selectedSession: tracker.focusedSession,
            now: Date()
        )
        if snapshot.sessionCount > 0 || stats.doneToday > 0 || stats.totalActiveSeconds >= 60 {
            let statsItem = NSMenuItem(title: TouchBarAppearancePlanner.statsText(summary: stats), action: nil, keyEquivalent: "")
            statsItem.isEnabled = false
            menu.addItem(statsItem)
        }
        menu.addItem(.separator())

        for session in tracker.sessions.prefix(8) {
            menu.addItem(menuItem(for: session))
        }
        if !tracker.sessions.isEmpty { menu.addItem(.separator()) }

        let openTouchBar = NSMenuItem(
            title: "Open on Touch Bar",
            action: #selector(openOnTouchBar),
            keyEquivalent: ""
        )
        openTouchBar.target = self
        openTouchBar.isEnabled = ShellCopy.openTouchBarEnabled(for: snapshot)
        menu.addItem(openTouchBar)

        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let about = NSMenuItem(title: "About AgenticBAR", action: #selector(openAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let version = NSMenuItem(title: "Version \(appVersion)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)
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

    private func menuItem(for session: AgentSession) -> NSMenuItem {
        let title = "\(TouchBarAppearancePlanner.longStateName(for: session.state)) — \(session.taskName) · \(TouchBarAppearancePlanner.compactElapsed(session.elapsedSeconds))"
        guard session.state == .waitingApproval else {
            let item = NSMenuItem(title: title, action: #selector(sessionMenuItemClicked(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = SessionMenuToken(sessionID: session.id, approval: nil)
            return item
        }

        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.addItem(actionItem(title: "Open Terminal", sessionID: session.id, approval: nil))
        submenu.addItem(actionItem(title: "Allow", sessionID: session.id, approval: .allowOnce))
        submenu.addItem(actionItem(title: "Always Allow", sessionID: session.id, approval: .alwaysAllow))
        submenu.addItem(actionItem(title: "Reject", sessionID: session.id, approval: .reject))
        parent.submenu = submenu
        return parent
    }

    private func actionItem(title: String, sessionID: String, approval: ApprovalAction?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(sessionMenuItemClicked(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = SessionMenuToken(sessionID: sessionID, approval: approval)
        return item
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        if let version, !version.isEmpty, version != "1.0" { return version }
        return "1.0.1"
    }

    private func updateMenuState() {
        let attention = permissionMessage == nil && tracker.sessions.contains { $0.state == .waitingApproval }
        let error = permissionMessage != nil
        let imageState = error ? "error" : (attention ? "attention" : "normal")
        if imageState != menuImageState {
            menuImageState = imageState
            if let image = MenuBarArtwork.image(attention: attention, error: error) {
                image.isTemplate = true
                statusItem?.button?.imagePosition = .imageOnly
                statusItem?.button?.imageScaling = .scaleProportionallyDown
                statusItem?.button?.image = image
            }
        }
        let snapshot = shellSnapshot()
        let stats = SessionStatsPlanner.summary(
            sessions: tracker.sessions,
            completions: tracker.completionEvents,
            selectedSession: tracker.focusedSession,
            now: Date()
        )
        let fingerprint = [
            ShellCopy.statusTitle(for: snapshot),
            ShellCopy.touchBarDetail(for: snapshot) ?? "",
            ShellCopy.showsAccessibilityAction(for: snapshot) ? "a11y" : "trusted",
            attention ? "attention" : (error ? "error" : "normal"),
            TouchBarAppearancePlanner.statsText(summary: stats),
            tracker.sessions.map { "\($0.id)|\($0.taskName)|\($0.state.rawValue)|\(TouchBarAppearancePlanner.compactElapsed($0.elapsedSeconds))" }.joined(separator: ";"),
            LoginItemController.isEnabled ? "login" : "nologin",
            appVersion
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
        guard ShellCopy.openTouchBarEnabled(for: shellSnapshot()) else { return }
        _ = touchBarController.setEnabled(true)
        touchBarController.expandExpandedBar()
    }

    @objc private func sessionMenuItemClicked(_ sender: NSMenuItem) {
        guard let token = sender.representedObject as? SessionMenuToken,
              let session = tracker.session(id: token.sessionID) else { return }
        if let approval = token.approval {
            sendApproval(approval, to: session)
        } else {
            activate(session)
        }
    }

    @objc private func requestAccessibility() {
        accessibilityTrusted = KeySender.ensureTrusted()
        updateMenuState()
    }

    @objc private func openSettings() {
        let controller = SettingsWindowController(
            config: config,
            launchAtLogin: LoginItemController.isEnabled,
            touchBarDetail: ShellCopy.touchBarDetail(for: shellSnapshot())
        ) { [weak self] newConfig, launchAtLogin in
            guard let self else { return }
            let normalized = newConfig.normalized()
            let hotKeyChanged = normalized.openTouchBarHotKey != self.config.openTouchBarHotKey
            self.config = normalized
            self.configStore.save(self.config)
            if hotKeyChanged { self.setUpGlobalHotKey() }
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

private final class SessionMenuToken: NSObject {
    let sessionID: String
    let approval: ApprovalAction?

    init(sessionID: String, approval: ApprovalAction?) {
        self.sessionID = sessionID
        self.approval = approval
    }
}
