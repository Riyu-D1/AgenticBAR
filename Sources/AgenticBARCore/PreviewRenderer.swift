import AppKit

public enum PreviewRenderError: Error, CustomStringConvertible {
    case bitmapUnavailable
    case pngEncodingFailed

    public var description: String {
        switch self {
        case .bitmapUnavailable: return "could not create bitmap"
        case .pngEncodingFailed: return "could not encode PNG"
        }
    }
}

/// Offscreen renders of the same control factories used by the live Touch
/// Bar. The manual layout mirrors the system-modal ordering closely enough to
/// review spacing, truncation, states, and typography without private APIs.
public struct PreviewRenderer {
    public static let touchBarPointSize = NSSize(width: 1085, height: 30)
    public static let touchBarPixelSize = NSSize(width: 2170, height: 60)
    public static let trayPixelSize = NSSize(width: 128, height: 60)

    public init() {}

    @discardableResult
    public func renderAll(to directory: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var written: [URL] = []

        for (name, appearance) in [
            ("tray-idle", TouchBarAppearancePlanner.trayAppearance(sessions: [], reduceMotion: false)),
            ("tray-working", TouchBarAppearancePlanner.trayAppearance(sessions: [PreviewFixtures.workingSession], reduceMotion: true)),
            ("tray-approval", TouchBarAppearancePlanner.trayAppearance(sessions: [PreviewFixtures.approvalSession], reduceMotion: true)),
            ("tray-multi", TouchBarAppearancePlanner.trayAppearance(sessions: PreviewFixtures.threeSessions, reduceMotion: true)),
            ("tray-done", TouchBarAppearancePlanner.trayAppearance(sessions: [PreviewFixtures.doneSession], reduceMotion: true))
        ] {
            let url = directory.appendingPathComponent("\(name).png")
            try renderTrayButton(appearance: appearance, to: url)
            written.append(url)
        }

        let oneStats = PreviewFixtures.stats(for: [PreviewFixtures.approvalSession])
        let threeStats = PreviewFixtures.stats(for: PreviewFixtures.threeSessions)
        let expandedRenders: [(String, ExpandedPreviewKind)] = [
            ("expanded-list-one-session", .list(sessions: [PreviewFixtures.approvalSession], stats: oneStats)),
            ("expanded-list-three-sessions", .list(sessions: PreviewFixtures.threeSessions, stats: threeStats)),
            ("expanded-stats", .list(sessions: PreviewFixtures.threeSessions, stats: threeStats)),
            ("expanded-detail", .detail(session: PreviewFixtures.detailSession, showsApproval: true)),
            ("expanded-empty", .message(.empty)),
            ("expanded-devin-not-found", .message(.devinNotFound)),
            ("expanded-error", .message(.error("Terminal Automation permission needed")))
        ]
        for (name, kind) in expandedRenders {
            let url = directory.appendingPathComponent("\(name).png")
            try renderExpanded(kind, to: url)
            written.append(url)
        }
        return written
    }

    public func renderTrayButton(appearance: TrayButtonAppearance, to url: URL) throws {
        let scene = PreviewScene(frame: NSRect(origin: .zero, size: TrayButtonFactory.buttonSize))
        let button = TrayButtonFactory.makeButton(target: nil, action: nil)
        TrayButtonFactory.apply(appearance, to: button)
        button.frame = NSRect(origin: .zero, size: TrayButtonFactory.buttonSize)
        button.alphaValue = CGFloat(appearance.opacity)
        scene.addSubview(button)
        let bitmap = try renderBitmap(scene: scene, pixelSize: Self.trayPixelSize)
        try writePNG(bitmap: bitmap, to: url)
    }

    public enum ExpandedPreviewKind {
        case list(sessions: [AgentSession], stats: SessionStatsSummary)
        case detail(session: AgentSession, showsApproval: Bool)
        case message(ExpandedContentStatus)
    }

    public func renderExpanded(_ kind: ExpandedPreviewKind, to url: URL) throws {
        let scene = PreviewScene(frame: NSRect(origin: .zero, size: Self.touchBarPointSize))
        let isDetail: Bool
        if case .detail = kind { isDetail = true } else { isDetail = false }
        let navigation = ExpandedControlFactory.makeNavigationButton(isDetail: isDetail, target: nil, action: nil)
        navigation.frame = NSRect(x: 8, y: 3, width: 38, height: 24)
        scene.addSubview(navigation)

        switch kind {
        case .list(let sessions, let stats):
            let statsText = TouchBarAppearancePlanner.statsText(summary: stats)
            let measured = ExpandedTouchBarController.measureStatsTextWidth(statsText)
            let layout = TouchBarLayoutPlanner.listLayout(measuredStatsTextWidth: measured)
            var x: CGFloat = 56
            let width = min(layout.scrubberWidth, max(180, CGFloat(sessions.count) * 176))
            let buttonWidth = (width - CGFloat(max(0, sessions.count - 1)) * 6) / CGFloat(max(1, sessions.count))
            for session in sessions {
                let button = ExpandedControlFactory.makeSessionButton(
                    session: session,
                    displayElapsedSeconds: session.elapsedSeconds,
                    isSelected: session.id == sessions.first?.id,
                    target: nil,
                    action: nil
                )
                button.frame = NSRect(x: x, y: 3, width: buttonWidth, height: 24)
                scene.addSubview(button)
                x += buttonWidth + 6
            }
            let statsLabel = ExpandedControlFactory.makeStatsLabel(text: statsText)
            statsLabel.frame = NSRect(x: 1085 - layout.statsWidth - 8, y: 6, width: layout.statsWidth, height: 18)
            scene.addSubview(statsLabel)

        case .detail(let session, let showsApproval):
            let statsText = TouchBarAppearancePlanner.statsText(summary: PreviewFixtures.stats(for: [session]), compact: true)
            let measured = ExpandedTouchBarController.measureStatsTextWidth(statsText)
            let layout = TouchBarLayoutPlanner.detailLayout(measuredStatsTextWidth: measured)
            let detail = SessionDetailView(
                session: session,
                displayElapsedSeconds: session.elapsedSeconds,
                showsApproval: showsApproval,
                openTarget: nil,
                openAction: nil,
                approvalTarget: nil,
                approvalAction: nil,
                width: layout.detailWidth
            )
            detail.frame = NSRect(x: 56, y: 1, width: layout.detailWidth, height: 28)
            scene.addSubview(detail)
            detail.needsLayout = true
            detail.layoutSubtreeIfNeeded()
            let statsLabel = ExpandedControlFactory.makeStatsLabel(text: statsText)
            statsLabel.frame = NSRect(x: 1085 - layout.statsWidth - 8, y: 6, width: layout.statsWidth, height: 18)
            scene.addSubview(statsLabel)

        case .message(let status):
            let label = ExpandedControlFactory.makeMessageLabel(text: status.message)
            label.frame = NSRect(x: 90, y: 6, width: 840, height: 18)
            scene.addSubview(label)
        }

        let bitmap = try renderBitmap(scene: scene, pixelSize: Self.touchBarPixelSize)
        try writePNG(bitmap: bitmap, to: url)
    }

    private func writePNG(bitmap: NSBitmapImageRep, to url: URL) throws {
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw PreviewRenderError.pngEncodingFailed
        }
        try data.write(to: url, options: .atomic)
    }

    private func renderBitmap(scene: NSView, pixelSize: NSSize) throws -> NSBitmapImageRep {
        scene.layoutSubtreeIfNeeded()
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(pixelSize.width),
            pixelsHigh: Int(pixelSize.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw PreviewRenderError.bitmapUnavailable
        }
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw PreviewRenderError.bitmapUnavailable
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.saveGraphicsState()
        let scale = pixelSize.width / scene.bounds.width
        let transform = NSAffineTransform()
        transform.scale(by: scale)
        transform.concat()
        scene.displayIgnoringOpacity(scene.bounds, in: context)
        context.restoreGraphicsState()
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()
        return bitmap
    }
}

private final class PreviewScene: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        dirtyRect.fill()
        NSColor(white: 0.11, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
    }
}

public enum PreviewFixtures {
    public static let approvalSession = session(
        id: "fixture-approval",
        task: "Migration tests",
        state: .waitingApproval,
        window: 12,
        elapsedSeconds: 754,
        modelName: "swe-2.1-max",
        activity: "Waiting to run tests"
    )

    public static let workingSession = session(
        id: "fixture-working",
        task: "Build release",
        state: .working,
        window: 10,
        elapsedSeconds: 1_830,
        modelName: "swe-2.1-max",
        activity: "Running tools"
    )

    public static let doneSession = session(
        id: "fixture-docs",
        task: "Refresh user guide",
        state: .done,
        window: 30,
        elapsedSeconds: 2_760,
        modelName: "swe-2.1-max",
        activity: "Finished documentation pass"
    )

    public static let detailSession = session(
        id: "fixture-detail",
        task: "Stabilize the migration test suite",
        state: .waitingApproval,
        window: 12,
        elapsedSeconds: 754,
        modelName: "swe-2.1-max",
        activity: "Waiting to run migration tests"
    )

    public static let threeSessions = [
        workingSession,
        session(
            id: "fixture-review",
            task: "Review API patch",
            state: .idle,
            window: 20,
            elapsedSeconds: 514,
            modelName: "sonnet",
            activity: "Ready for input"
        ),
        doneSession
    ]

    public static func stats(for sessions: [AgentSession]) -> SessionStatsSummary {
        SessionStatsPlanner.summary(
            sessions: sessions,
            completions: [SessionCompletion(sessionID: doneSession.id, finishedAt: Date())],
            selectedSession: sessions.first,
            now: Date()
        )
    }

    private static func session(id: String,
                                task: String,
                                state: SessionState,
                                window: Int,
                                elapsedSeconds: TimeInterval,
                                modelName: String?,
                                activity: String) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "preview-fixture",
            taskName: task,
            state: state,
            windowID: window,
            tty: nil,
            elapsedSeconds: elapsedSeconds,
            timeSource: .workingClock,
            processKey: "fixture-\(id)",
            modelName: modelName == "swe-2.1-max" ? "SWE-2.1 Max" : modelName,
            permissionMode: "bypass",
            contextTokensUsed: 174_000,
            contextTokenLimit: 262_000,
            contextUsagePercent: 66,
            lastActivity: activity
        )
    }
}
