import AppKit
import QuartzCore
import os

private final class PassthroughImageView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Owns the single persistent tray item. It never touches or recreates the
/// system's brightness, volume, mute, Siri, or other Control Strip items.
public final class SystemTrayTouchBarController: NSObject {
    public var onTap: (() -> Void)?

    private var trayItem: NSCustomTouchBarItem?
    private var trayButton: NSButton?
    private var markImageView: NSImageView?
    private var completionOverlay: NSImageView?
    private var appliedAppearance: TrayButtonAppearance?

    public private(set) var isInstalled = false

    @discardableResult
    public func install() -> Bool {
        guard !isInstalled else { return true }
        guard SystemModalTouchBar.supportsSystemTray else { return false }

        SystemModalTouchBar.showsNativeCloseBox(true)
        let button = TrayButtonFactory.makeButton(target: self, action: #selector(trayTapped))
        button.wantsLayer = true
        let mark = PassthroughImageView(image: button.image ?? NSImage())
        mark.frame = NSRect(x: 18, y: 5, width: 28, height: 20)
        mark.imageScaling = .scaleNone
        mark.wantsLayer = true
        button.image = nil
        button.addSubview(mark)
        markImageView = mark

        let overlay = PassthroughImageView()
        overlay.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Session complete")
        overlay.contentTintColor = .systemGreen
        overlay.frame = NSRect(x: 22, y: 5, width: 20, height: 20)
        overlay.wantsLayer = true
        overlay.alphaValue = 0
        button.addSubview(overlay)
        completionOverlay = overlay

        let item = NSCustomTouchBarItem(identifier: SystemModalTouchBar.trayItemIdentifier)
        item.view = button
        SystemModalTouchBar.addSystemTrayItem(item)
        SystemModalTouchBar.setControlStripPresence(true)

        trayButton = button
        trayItem = item
        isInstalled = true
        return true
    }

    /// Re-registers the already-retained tray item and re-asserts mini-strip
    /// presence. Both calls are intentionally idempotent: ControlStrip can drop
    /// either one after app switches, wake, or strip geometry transitions.
    public func reassertPresence() {
        guard isInstalled, let trayItem else { return }
        SystemModalTouchBar.showsNativeCloseBox(true)
        SystemModalTouchBar.addSystemTrayItem(trayItem)
        SystemModalTouchBar.setControlStripPresence(true)
    }

    public func uninstall() {
        guard isInstalled, let trayItem else { return }
        markImageView?.layer?.removeAnimation(forKey: Self.pulseAnimationKey)
        SystemModalTouchBar.setControlStripPresence(false)
        SystemModalTouchBar.removeSystemTrayItem(trayItem)
        trayButton = nil
        markImageView = nil
        completionOverlay = nil
        self.trayItem = nil
        appliedAppearance = nil
        isInstalled = false
    }

    public func update(_ appearance: TrayButtonAppearance) {
        guard isInstalled, let trayButton else { return }
        if appliedAppearance != appearance {
            TrayButtonFactory.apply(appearance, to: trayButton)
            markImageView?.image = trayButton.image
            trayButton.image = nil
            applyMotion(appearance)
            appliedAppearance = appearance
        }
    }

    private func applyMotion(_ appearance: TrayButtonAppearance) {
        guard let layer = markImageView?.layer else { return }
        layer.removeAnimation(forKey: Self.pulseAnimationKey)
        let motion = TouchBarAppearancePlanner.trayMotion(for: appearance)
        layer.opacity = Float(motion.maximumOpacity)

        guard motion.pulses else {
            layer.opacity = Float(appearance.opacity)
            return
        }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = motion.minimumOpacity
        pulse.toValue = motion.maximumOpacity
        pulse.duration = motion.duration
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        if #available(macOS 12.0, *) {
            pulse.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 15, preferred: 15)
        }
        layer.add(pulse, forKey: Self.pulseAnimationKey)
    }

    public func performCompletionFlourish(reduceMotion: Bool) {
        guard let overlay = completionOverlay, let layer = overlay.layer else { return }
        layer.removeAllAnimations()
        overlay.alphaValue = 0

        let opacity = CAKeyframeAnimation(keyPath: "opacity")
        opacity.values = [0, 1, 1, 0]
        opacity.keyTimes = [0, 0.18, 0.7, 1]
        opacity.duration = 0.55
        opacity.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(opacity, forKey: Self.completionOpacityAnimationKey)

        if !reduceMotion {
            let scale = CAKeyframeAnimation(keyPath: "transform.scale")
            scale.values = [0.88, 1.04, 1.0]
            scale.keyTimes = [0, 0.45, 1]
            scale.duration = 0.4
            scale.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.add(scale, forKey: Self.completionScaleAnimationKey)
        }

        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    @objc private func trayTapped() {
        AgenticBarLog.touchBar.info("tray tap received")
        onTap?()
    }

    internal var installedButtonForTesting: NSButton? {
        trayButton
    }

    private static let pulseAnimationKey = "dev.agenticbar.tray.pulse"
    private static let completionOpacityAnimationKey = "dev.agenticbar.tray.completion.opacity"
    private static let completionScaleAnimationKey = "dev.agenticbar.tray.completion.scale"
}
