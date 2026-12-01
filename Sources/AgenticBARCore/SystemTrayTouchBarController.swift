import AppKit
import QuartzCore

/// Owns the single persistent tray item. It never touches or recreates the
/// system's brightness, volume, mute, Siri, or other Control Strip items.
public final class SystemTrayTouchBarController: NSObject {
    public var onTap: (() -> Void)?

    private var trayItem: NSCustomTouchBarItem?
    private var trayButton: NSButton?
    private var appliedAppearance: TrayButtonAppearance?

    public private(set) var isInstalled = false

    @discardableResult
    public func install() -> Bool {
        guard !isInstalled else { return true }
        guard SystemModalTouchBar.supportsSystemTray else { return false }

        SystemModalTouchBar.showsNativeCloseBox(true)
        let button = TrayButtonFactory.makeButton(target: self, action: #selector(trayTapped))
        button.wantsLayer = true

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
        trayButton?.layer?.removeAnimation(forKey: Self.pulseAnimationKey)
        SystemModalTouchBar.setControlStripPresence(false)
        SystemModalTouchBar.removeSystemTrayItem(trayItem)
        trayButton = nil
        self.trayItem = nil
        appliedAppearance = nil
        isInstalled = false
    }

    public func update(_ appearance: TrayButtonAppearance) {
        guard isInstalled, let trayButton else { return }
        if appliedAppearance != appearance {
            TrayButtonFactory.apply(appearance, to: trayButton)
            applyMotion(appearance, to: trayButton)
            appliedAppearance = appearance
        }
    }

    private func applyMotion(_ appearance: TrayButtonAppearance, to button: NSButton) {
        guard let layer = button.layer else { return }
        layer.removeAnimation(forKey: Self.pulseAnimationKey)
        layer.opacity = Float(appearance.opacity)

        guard appearance.pulse else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = max(0.42, appearance.opacity - 0.34)
        pulse.toValue = 1.0
        pulse.duration = 1.8
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        if #available(macOS 12.0, *) {
            pulse.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 24, preferred: 24)
        }
        layer.add(pulse, forKey: Self.pulseAnimationKey)
    }

    @objc private func trayTapped() {
        onTap?()
    }

    private static let pulseAnimationKey = "dev.agenticbar.tray.pulse"
}
