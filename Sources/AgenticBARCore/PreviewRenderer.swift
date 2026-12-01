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
/// Bar. The system-owned close button is represented with a native xmark
/// button for layout only; AgenticBAR does not install that button itself.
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
            ("tray-approval", TouchBarAppearancePlanner.trayAppearance(sessions: [PreviewFixtures.approvalSession], reduceMotion: false)),
            ("tray-multi", TouchBarAppearancePlanner.trayAppearance(sessions: PreviewFixtures.threeSessions, reduceMotion: true))
        ] {
            let url = directory.appendingPathComponent("\(name).png")
            try renderTrayButton(appearance: appearance, to: url)
            written.append(url)
        }

        for (name, sessions, approval) in [
            ("expanded-one-session", [PreviewFixtures.approvalSession], PreviewFixtures.approvalSession),
            ("expanded-three-sessions", PreviewFixtures.threeSessions, nil)
        ] {
            let url = directory.appendingPathComponent("\(name).png")
            try renderExpanded(sessions: sessions, approvalSession: approval, to: url)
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

    public func renderExpanded(sessions: [AgentSession],
                               approvalSession: AgentSession?,
                               to url: URL) throws {
        let scene = PreviewScene(frame: NSRect(origin: .zero, size: Self.touchBarPointSize))
        let selectedID = approvalSession?.id ?? sessions.first?.id

        let close = ExpandedControlFactory.makePreviewCloseButton(target: nil, action: nil)
        close.frame = NSRect(x: 8, y: 3, width: 48, height: 24)
        scene.addSubview(close)

        var x: CGFloat = 66
        let sessionControl = ExpandedControlFactory.makeSessionControl(
            sessions: sessions,
            selectedSessionID: selectedID,
            target: nil,
            action: nil
        )
        let fittingWidth = sessionControl.fittingSize.width
        let fallbackWidth: CGFloat = sessions.count > 1 ? 620 : 360
        let maximumWidth: CGFloat = sessions.count > 1 ? 720 : 430
        let sessionWidth = min(max(fittingWidth, 120, fallbackWidth), maximumWidth)
        sessionControl.frame = NSRect(x: x, y: 3, width: sessionWidth, height: 24)
        scene.addSubview(sessionControl)
        x += sessionWidth + 10

        let buttonHeight: CGFloat = 24
        let approvalWidths: [ApprovalAction: CGFloat] = [.allowOnce: 78, .alwaysAllow: 86, .reject: 78]
        let approvalSpacing: CGFloat = 8
        let approvalTotal = approvalSession == nil ? 0 : approvalWidths.values.reduce(0, +) + approvalSpacing * 2
        let rightEdge = Self.touchBarPointSize.width - 10 - approvalTotal - (approvalSession == nil ? 0 : 10)

        let selected = sessions.first { $0.id == selectedID } ?? sessions.first
        let stats = ExpandedControlFactory.makeStatsLabel(
            text: TouchBarAppearancePlanner.statsText(sessions: sessions, selectedSession: selected)
        )
        let statsWidth = min(stats.fittingSize.width, max(160, rightEdge - x - 8))
        stats.frame = NSRect(x: x, y: 6, width: statsWidth, height: 18)
        scene.addSubview(stats)

        if approvalSession != nil {
            var approvalX = Self.touchBarPointSize.width - 10 - approvalTotal
            for action in [ApprovalAction.allowOnce, .alwaysAllow, .reject] {
                let button = ExpandedControlFactory.makeApprovalButton(action: action, target: nil, action: nil)
                button.frame = NSRect(x: approvalX, y: 3, width: approvalWidths[action] ?? 80, height: buttonHeight)
                scene.addSubview(button)
                approvalX += (approvalWidths[action] ?? 80) + approvalSpacing
            }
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
        modelName: "swe-2.1-max"
    )

    public static let workingSession = session(
        id: "fixture-working",
        task: "Build release",
        state: .working,
        window: 10,
        elapsedSeconds: 1_830,
        modelName: "swe-2.1-max"
    )

    public static let threeSessions = [
        workingSession,
        session(
            id: "fixture-review",
            task: "Review API patch",
            state: .idle,
            window: 20,
            elapsedSeconds: 514,
            modelName: "sonnet"
        ),
        session(
            id: "fixture-docs",
            task: "Refresh user guide",
            state: .done,
            window: 30,
            elapsedSeconds: 2_760,
            modelName: "swe-2.1-max"
        )
    ]

    private static func session(id: String,
                                task: String,
                                state: SessionState,
                                window: Int,
                                elapsedSeconds: TimeInterval,
                                modelName: String?) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "preview-fixture",
            taskName: task,
            state: state,
            windowID: window,
            tty: nil,
            elapsedSeconds: elapsedSeconds,
            modelName: modelName
        )
    }
}
