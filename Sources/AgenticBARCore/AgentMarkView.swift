import AppKit
import QuartzCore

/// AgenticBAR's original agent mark. It is drawn in code as three linked,
/// open hexagonal cells. The shape is merely inspired by the geometric brand
/// language of modern coding agents; it is not copied from Cognition's logo
/// assets and is not represented as an official Devin logo.
public final class AgentMarkView: NSView {
    private let containerLayer = CALayer()
    private var hexagonLayers: [CAShapeLayer] = []
    private let connectorLayer = CAShapeLayer()
    private let checkLayer = CAShapeLayer()
    private var animationKind: MarkAnimation = .still

    private var normalStrokeColor: CGColor {
        NSColor(srgbRed: 0.28, green: 0.72, blue: 0.96, alpha: 1).cgColor
    }
    private var normalFillColor: CGColor {
        NSColor(srgbRed: 0.12, green: 0.48, blue: 0.72, alpha: 0.20).cgColor
    }
    private var amberColor: CGColor { NSColor.systemOrange.cgColor }

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.addSublayer(containerLayer)
        buildMark()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var intrinsicContentSize: NSSize {
        NSSize(width: 32, height: 30)
    }

    public override func layout() {
        super.layout()
        containerLayer.frame = bounds.insetBy(dx: 2, dy: 1)
        updatePaths()
    }

    private func buildMark() {
        for index in 0..<3 {
            let shape = CAShapeLayer()
            shape.lineWidth = 1.8
            shape.lineJoin = .round
            shape.strokeColor = normalStrokeColor
            shape.fillColor = normalFillColor
            shape.opacity = index == 1 ? 0.95 : 0.86
            hexagonLayers.append(shape)
            containerLayer.addSublayer(shape)
        }

        connectorLayer.lineWidth = 1.5
        connectorLayer.lineCap = .round
        connectorLayer.strokeColor = normalStrokeColor
        connectorLayer.fillColor = nil
        connectorLayer.opacity = 0.72
        containerLayer.addSublayer(connectorLayer)

        checkLayer.lineWidth = 2.4
        checkLayer.lineCap = .round
        checkLayer.lineJoin = .round
        checkLayer.strokeColor = NSColor.systemGreen.cgColor
        checkLayer.fillColor = nil
        checkLayer.opacity = 0
        checkLayer.strokeEnd = 0
        containerLayer.addSublayer(checkLayer)
        updatePaths()
    }

    private func updatePaths() {
        guard containerLayer.bounds.width > 0 else { return }
        let bounds = containerLayer.bounds
        let centers = [
            CGPoint(x: bounds.width * 0.30, y: bounds.height * 0.64),
            CGPoint(x: bounds.width * 0.70, y: bounds.height * 0.64),
            CGPoint(x: bounds.width * 0.50, y: bounds.height * 0.27)
        ]
        let radius = min(bounds.width, bounds.height) * 0.19
        for (layer, center) in zip(hexagonLayers, centers) {
            layer.path = hexagonPath(center: center, radius: radius)
        }

        let connector = CGMutablePath()
        connector.move(to: CGPoint(x: centers[0].x + radius * 0.78, y: centers[0].y - radius * 0.22))
        connector.addLine(to: CGPoint(x: centers[1].x - radius * 0.78, y: centers[1].y - radius * 0.22))
        connector.move(to: CGPoint(x: centers[0].x + radius * 0.44, y: centers[0].y - radius * 0.70))
        connector.addLine(to: CGPoint(x: centers[2].x - radius * 0.46, y: centers[2].y + radius * 0.68))
        connector.move(to: CGPoint(x: centers[1].x - radius * 0.44, y: centers[1].y - radius * 0.70))
        connector.addLine(to: CGPoint(x: centers[2].x + radius * 0.46, y: centers[2].y + radius * 0.68))
        connectorLayer.path = connector

        let check = CGMutablePath()
        check.move(to: CGPoint(x: bounds.width * 0.30, y: bounds.height * 0.48))
        check.addLine(to: CGPoint(x: bounds.width * 0.46, y: bounds.height * 0.31))
        check.addLine(to: CGPoint(x: bounds.width * 0.74, y: bounds.height * 0.69))
        checkLayer.path = check
    }

    private func hexagonPath(center: CGPoint, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for index in 0..<6 {
            let angle = CGFloat(index) * .pi / 3 - .pi / 6
            let point = CGPoint(x: center.x + cos(angle) * radius,
                                y: center.y + sin(angle) * radius)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    public func apply(animation: MarkAnimation) {
        animationKind = animation
        containerLayer.removeAllAnimations()
        checkLayer.removeAllAnimations()
        resetPresentation()
        guard animation != .still else { return }

        switch animation {
        case .still:
            break
        case .breathe:
            let scale = timingAnimation(keyPath: "transform.scale", from: 0.93, to: 1.07,
                                        duration: TouchBarMotionTiming.workingCycle)
            let rotation = timingAnimation(keyPath: "transform.rotation.z", from: -0.09, to: 0.09,
                                           duration: TouchBarMotionTiming.workingCycle)
            containerLayer.add(scale, forKey: "agenticbar.mark.breathe.scale")
            containerLayer.add(rotation, forKey: "agenticbar.mark.breathe.rotation")
        case .pulseAmber:
            setStroke(color: amberColor)
            let scale = timingAnimation(keyPath: "transform.scale", from: 0.94, to: 1.13,
                                        duration: TouchBarMotionTiming.approvalCycle)
            let opacity = timingAnimation(keyPath: "opacity", from: 0.72, to: 1.0,
                                          duration: TouchBarMotionTiming.approvalCycle)
            containerLayer.add(scale, forKey: "agenticbar.mark.pulse.scale")
            containerLayer.add(opacity, forKey: "agenticbar.mark.pulse.opacity")
        case .checkFlourish:
            checkLayer.opacity = 0
            checkLayer.strokeEnd = 0

            let draw = CABasicAnimation(keyPath: "strokeEnd")
            draw.fromValue = 0
            draw.toValue = 1
            draw.duration = 0.58
            draw.timingFunction = CAMediaTimingFunction(name: .easeOut)
            capFrameRate(draw)

            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.25, 0.68, 1]
            fade.duration = TouchBarMotionTiming.doneCycle
            capFrameRate(fade)

            let settle = CAKeyframeAnimation(keyPath: "transform.scale")
            settle.values = [1.0, 1.14, 1.0]
            settle.keyTimes = [0, 0.32, 1]
            settle.duration = TouchBarMotionTiming.doneCycle
            capFrameRate(settle)

            checkLayer.add(draw, forKey: "agenticbar.mark.check.draw")
            checkLayer.add(fade, forKey: "agenticbar.mark.check.fade")
            containerLayer.add(settle, forKey: "agenticbar.mark.check.settle")
        }
    }

    /// Deterministic pose used only by the offscreen preview renderer. It uses
    /// the same cycle lengths and amplitudes as the Core Animation versions.
    public func applyPreviewTime(_ time: TimeInterval) {
        containerLayer.removeAllAnimations()
        checkLayer.removeAllAnimations()
        resetPresentation()

        switch animationKind {
        case .still:
            break
        case .breathe:
            let phase = sin((time / TouchBarMotionTiming.workingCycle) * 2 * .pi)
            setContainerTransform(scale: 1.0 + 0.07 * phase, rotation: 0.09 * phase)
        case .pulseAmber:
            let phase = (0.5 - 0.5 * cos((time / TouchBarMotionTiming.approvalCycle) * 2 * .pi))
            setStroke(color: amberColor)
            containerLayer.opacity = Float(0.72 + 0.28 * phase)
            setContainerTransform(scale: 0.94 + 0.19 * phase, rotation: 0)
        case .checkFlourish:
            let progress = min(max(time / 0.58, 0), 1)
            checkLayer.strokeEnd = progress
            checkLayer.opacity = time < 1.36 ? 1 : Float(max(0, 1 - (time - 1.36) / 0.64))
            let scale = time < 0.64 ? 1 + 0.14 * (time / 0.64) : max(1, 1.14 - 0.14 * ((time - 0.64) / 1.36))
            setContainerTransform(scale: scale, rotation: 0)
        }
    }

    private func resetPresentation() {
        containerLayer.opacity = 1
        setContainerTransform(scale: 1, rotation: 0)
        setStroke(color: normalStrokeColor)
        checkLayer.opacity = 0
        checkLayer.strokeEnd = 0
    }

    private func setStroke(color: CGColor) {
        hexagonLayers.forEach { $0.strokeColor = color }
        connectorLayer.strokeColor = color
    }

    private func setContainerTransform(scale: CGFloat, rotation: CGFloat) {
        containerLayer.setAffineTransform(CGAffineTransform.identity
            .rotated(by: rotation)
            .scaledBy(x: scale, y: scale))
    }

    private func timingAnimation(keyPath: String,
                                 from: Any,
                                 to: Any,
                                 duration: TimeInterval) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = duration / 2
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        capFrameRate(animation)
        return animation
    }

    private func capFrameRate(_ animation: CAAnimation) {
        if #available(macOS 12.0, *) {
            animation.preferredFrameRateRange = CAFrameRateRange(
                minimum: 12,
                maximum: TouchBarMotionTiming.maximumFramesPerSecond,
                preferred: TouchBarMotionTiming.maximumFramesPerSecond
            )
        }
    }
}
