import AppKit
import QuartzCore

public enum TouchBarViewEffects {
    public static func capFrameRate(_ animation: CAAnimation) {
        if #available(macOS 12.0, *) {
            animation.preferredFrameRateRange = CAFrameRateRange(
                minimum: 12,
                maximum: TouchBarMotionTiming.maximumFramesPerSecond,
                preferred: TouchBarMotionTiming.maximumFramesPerSecond
            )
        }
    }

    public static func slideIn(_ view: NSView, distance: CGFloat = 18, delay: TimeInterval = 0) {
        guard let layer = preparedLayer(for: view) else { return }
        layer.opacity = 1
        layer.transform = CATransform3DIdentity

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = TouchBarMotionTiming.entranceDuration
        fade.beginTime = CACurrentMediaTime() + delay
        fade.fillMode = .backwards
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        capFrameRate(fade)

        let slide = CABasicAnimation(keyPath: "transform")
        slide.fromValue = NSValue(caTransform3D: CATransform3DMakeTranslation(distance, 0, 0))
        slide.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        slide.duration = TouchBarMotionTiming.entranceDuration
        slide.beginTime = CACurrentMediaTime() + delay
        slide.fillMode = .backwards
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        capFrameRate(slide)

        layer.add(fade, forKey: "agenticbar.entrance.fade")
        layer.add(slide, forKey: "agenticbar.entrance.slide")
    }

    public static func crossfadeIn(_ view: NSView, distance: CGFloat = 8) {
        slideIn(view, distance: distance, delay: 0)
    }

    public static func applyEntrancePreview(_ view: NSView, time: TimeInterval, distance: CGFloat) {
        guard let layer = preparedLayer(for: view) else { return }
        let progress = min(max(time / TouchBarMotionTiming.entranceDuration, 0), 1)
        let eased = 1 - pow(1 - progress, 3)
        layer.opacity = Float(eased)
        layer.transform = CATransform3DMakeTranslation(distance * (1 - eased), 0, 0)
    }

    private static func preparedLayer(for view: NSView) -> CALayer? {
        view.wantsLayer = true
        return view.layer
    }
}

public final class SessionPillButton: NSButton {
    public var tapAction: (() -> Void)?
    public var longPressAction: (() -> Void)?
    private var longPressFired = false
    private var shimmerLayer: CAGradientLayer?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        bezelStyle = .rounded
        wantsLayer = true

        let click = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
        click.allowedTouchTypes = .direct
        addGestureRecognizer(click)

        let longPress = NSPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.55
        longPress.allowedTouchTypes = .direct
        addGestureRecognizer(longPress)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func layout() {
        super.layout()
        shimmerLayer?.frame = CGRect(x: 0, y: 0, width: 72, height: max(bounds.height, 1))
        if shimmerLayer?.animation(forKey: "agenticbar.pill.shimmer") != nil {
            addShimmerAnimation()
        }
    }

    public func setShimmerEnabled(_ enabled: Bool) {
        shimmerLayer?.removeFromSuperlayer()
        shimmerLayer = nil
        guard enabled, let layer else { return }
        layer.masksToBounds = true

        let shimmer = CAGradientLayer()
        shimmer.frame = CGRect(x: 0, y: 0, width: 72, height: max(bounds.height, 1))
        shimmer.colors = [
            NSColor.white.withAlphaComponent(0).cgColor,
            NSColor.white.withAlphaComponent(0.24).cgColor,
            NSColor.white.withAlphaComponent(0).cgColor
        ]
        shimmer.locations = [0, 0.5, 1]
        shimmer.startPoint = CGPoint(x: 0, y: 0.5)
        shimmer.endPoint = CGPoint(x: 1, y: 0.5)
        shimmer.opacity = 0.9
        shimmer.zPosition = 1_000
        layer.addSublayer(shimmer)
        shimmerLayer = shimmer

        addShimmerAnimation()
    }

    private func addShimmerAnimation() {
        guard let shimmerLayer else { return }
        let sweep = CABasicAnimation(keyPath: "transform.translation.x")
        sweep.fromValue = -88
        sweep.toValue = max(bounds.width + 88, 120)
        sweep.duration = TouchBarMotionTiming.workingCycle
        sweep.repeatCount = .infinity
        sweep.timingFunction = CAMediaTimingFunction(name: .linear)
        TouchBarViewEffects.capFrameRate(sweep)
        shimmerLayer.add(sweep, forKey: "agenticbar.pill.shimmer")
    }

    public func applyShimmerPreviewTime(_ time: TimeInterval) {
        guard let shimmerLayer else { return }
        shimmerLayer.removeAllAnimations()
        let progress = (time / TouchBarMotionTiming.workingCycle).truncatingRemainder(dividingBy: 1)
        let start: CGFloat = -88
        let end = max(bounds.width + 88, 120)
        shimmerLayer.transform = CATransform3DMakeTranslation(start + (end - start) * progress, 0, 0)
    }

    @objc private func handleClick() {
        if longPressFired {
            longPressFired = false
            return
        }
        tapAction?()
    }

    @objc private func handleLongPress(_ recognizer: NSPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        longPressFired = true
        longPressAction?()
    }
}
