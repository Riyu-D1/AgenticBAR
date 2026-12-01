import AppKit
import ImageIO
import QuartzCore
import UniformTypeIdentifiers

/// A wide offscreen composition of the same controls used in the Touch Bar.
/// It is not a mockup: every control is created by TouchBarViewFactory, the
/// same factory used by TouchBarController.
public final class TouchBarSceneView: NSView {
    private let markView: AgentMarkView
    private var pillButtons: [SessionPillButton] = []
    private var approvalButtons: [NSButton] = []
    private var strippedAnimations = false

    public init(input: TouchBarController.Input, frame frameRect: NSRect) {
        let visualState = TouchBarAnimationPlanner.aggregateState(
            sessions: input.sessions,
            approvalSession: input.approvalSession
        )
        let plan = TouchBarAnimationPlanner.plan(for: visualState, reduceMotion: input.reduceMotion)

        markView = TouchBarViewFactory.makeMarkView(animation: plan.mark)
        var pills: [SessionPillButton] = []
        var approvals: [NSButton] = []
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        var x: CGFloat = 10
        let controlY: CGFloat = 4
        let controlHeight: CGFloat = 22

        let escape = TouchBarViewFactory.makeEscapeButton()
        escape.frame = NSRect(x: x, y: controlY, width: 52, height: controlHeight)
        addSubview(escape)
        x += 58

        markView.frame = NSRect(x: x, y: 0, width: 34, height: 30)
        addSubview(markView)
        x += 42

        for session in input.sessions {
            let pill = TouchBarViewFactory.makePill(
                session: session,
                focused: session.id == input.focusedSessionID,
                plan: plan
            )
            let width = min(max(CGFloat(session.taskName.count) * 7.2 + 42, 112), 170)
            pill.frame = NSRect(x: x, y: controlY, width: width, height: controlHeight)
            addSubview(pill)
            pills.append(pill)
            x += width + 7
        }
        pillButtons = pills

        if input.approvalSession != nil {
            x += 8
            for action in [ApprovalAction.allowOnce, .alwaysAllow, .reject] {
                let button = TouchBarViewFactory.makeApprovalButton(action: action, plan: plan)
                let width: CGFloat = action == .alwaysAllow ? 78 : 74
                button.frame = NSRect(x: x, y: controlY, width: width, height: controlHeight)
                addSubview(button)
                approvals.append(button)
                x += width + 7
            }
        }
        approvalButtons = approvals

        let controlWidth: CGFloat = 34
        let controlSpacing: CGFloat = 5
        let totalControlWidth = CGFloat(input.pinnedControls.count) * controlWidth
            + CGFloat(max(input.pinnedControls.count - 1, 0)) * controlSpacing
        var controlX = frame.width - 10 - totalControlWidth
        for control in input.pinnedControls {
            let button = TouchBarViewFactory.makeSystemControlButton(control: control)
            button.frame = NSRect(x: controlX, y: controlY, width: controlWidth, height: controlHeight)
            addSubview(button)
            controlX += controlWidth + controlSpacing
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        dirtyRect.fill()
        NSColor(white: 0.12, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
    }

    public func applyPreviewTime(_ time: TimeInterval) {
        if !strippedAnimations {
            stripAnimations(in: self)
            strippedAnimations = true
        }
        markView.applyPreviewTime(time)
        for pill in pillButtons {
            pill.applyShimmerPreviewTime(time)
        }
        for (index, button) in approvalButtons.enumerated() {
            let delay = CGFloat(index) * 0.05
            let localTime = time - TimeInterval(delay)
            if localTime < TouchBarMotionTiming.entranceDuration {
                TouchBarViewEffects.applyEntrancePreview(button, time: max(localTime, 0), distance: 22)
            } else if let layer = button.layer {
                layer.opacity = 1
                layer.transform = CATransform3DIdentity
            }
        }
    }

    private func stripAnimations(in view: NSView) {
        view.layer?.removeAllAnimations()
        view.layer?.sublayers?.forEach { $0.removeAllAnimations() }
        view.subviews.forEach(stripAnimations(in:))
    }
}

public enum PreviewRenderError: Error, CustomStringConvertible {
    case bitmapUnavailable
    case pngEncodingFailed
    case gifDestinationFailed
    case gifFinalizationFailed

    public var description: String {
        switch self {
        case .bitmapUnavailable: return "could not create bitmap"
        case .pngEncodingFailed: return "could not encode PNG"
        case .gifDestinationFailed: return "could not create GIF destination"
        case .gifFinalizationFailed: return "could not finalize GIF"
        }
    }
}

public struct PreviewRenderer {
    public static let pointSize = NSSize(width: 1085, height: 30)
    public static let pixelSize = NSSize(width: 2170, height: 60)

    public init() {}

    @discardableResult
    public func renderAll(to directory: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var written: [URL] = []

        for (name, input) in [
            ("idle", PreviewFixtures.idle),
            ("working", PreviewFixtures.working),
            ("multi-session", PreviewFixtures.multiSession),
            ("approval", PreviewFixtures.approval)
        ] {
            let url = directory.appendingPathComponent("\(name).png")
            try renderPNG(input: input, time: 0.65, to: url)
            written.append(url)
        }

        for (name, input, duration, frames) in [
            ("working", PreviewFixtures.working, TouchBarMotionTiming.workingCycle, 24),
            ("approval", PreviewFixtures.approval, TouchBarMotionTiming.approvalCycle, 18),
            ("done", PreviewFixtures.done, TouchBarMotionTiming.doneCycle, 24)
        ] {
            let url = directory.appendingPathComponent("\(name).gif")
            try renderGIF(input: input, duration: duration, frameCount: frames, to: url)
            written.append(url)
        }
        return written
    }

    public func renderPNG(input: TouchBarController.Input, time: TimeInterval, to url: URL) throws {
        let scene = makeScene(input: input, time: time)
        let bitmap = try renderBitmap(scene: scene)
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw PreviewRenderError.pngEncodingFailed
        }
        try data.write(to: url, options: .atomic)
    }

    public func renderGIF(input: TouchBarController.Input,
                          duration: TimeInterval,
                          frameCount: Int,
                          to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.gif.identifier as CFString,
            frameCount,
            nil
        ) else {
            throw PreviewRenderError.gifDestinationFailed
        }

        let fileProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ]
        CGImageDestinationSetProperties(destination, fileProperties as CFDictionary)

        let scene = makeScene(input: input, time: 0)
        let frameDelay = duration / Double(frameCount)
        for frame in 0..<frameCount {
            let time = Double(frame) * frameDelay
            scene.applyPreviewTime(time)
            let bitmap = try renderBitmap(scene: scene)
            guard let image = bitmap.cgImage else { throw PreviewRenderError.bitmapUnavailable }
            let frameProperties: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: frameDelay]
            ]
            CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
        }

        guard CGImageDestinationFinalize(destination) else {
            throw PreviewRenderError.gifFinalizationFailed
        }
    }

    private func makeScene(input: TouchBarController.Input, time: TimeInterval) -> TouchBarSceneView {
        let scene = TouchBarSceneView(
            input: input,
            frame: NSRect(origin: .zero, size: Self.pointSize)
        )
        scene.applyPreviewTime(time)
        scene.layoutSubtreeIfNeeded()
        return scene
    }

    private func renderBitmap(scene: TouchBarSceneView) throws -> NSBitmapImageRep {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(Self.pixelSize.width),
            pixelsHigh: Int(Self.pixelSize.height),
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
        let scale = Self.pixelSize.width / Self.pointSize.width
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

public enum PreviewFixtures {
    private static let controls = SystemControl.allCases

    public static let idle = input([
        session(id: "fixture-idle", task: "Review API patch", state: .idle, window: 11)
    ], focused: "fixture-idle")

    public static let working = input([
        session(id: "fixture-working", task: "Migration tests", state: .working, window: 12)
    ], focused: "fixture-working")

    public static let multiSession = input([
        session(id: "fixture-build", task: "Build release", state: .working, window: 10),
        session(id: "fixture-review", task: "Review API patch", state: .idle, window: 20),
        session(id: "fixture-docs", task: "Refresh user guide", state: .done, window: 30)
    ], focused: "fixture-review")

    public static let approval: TouchBarController.Input = {
        let waiting = session(id: "fixture-approval", task: "Run migration", state: .waitingApproval, window: 13)
        return input([waiting], focused: waiting.id, approval: waiting)
    }()

    public static let done = input([
        session(id: "fixture-done", task: "Release notes", state: .done, window: 14)
    ], focused: "fixture-done")

    private static func input(_ sessions: [AgentSession],
                              focused: String?,
                              approval: AgentSession? = nil) -> TouchBarController.Input {
        TouchBarController.Input(
            sessions: sessions,
            focusedSessionID: focused,
            approvalSession: approval,
            pinnedControls: controls,
            reduceMotion: false
        )
    }

    private static func session(id: String, task: String, state: SessionState, window: Int) -> AgentSession {
        AgentSession(
            id: id,
            sourceName: "preview-fixture",
            taskName: task,
            state: state,
            windowID: window,
            tty: nil
        )
    }
}
