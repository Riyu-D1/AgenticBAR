import AppKit

public enum MediaKeySender {
    private static let soundUp: Int32 = 0
    private static let soundDown: Int32 = 1
    private static let brightnessUp: Int32 = 2
    private static let brightnessDown: Int32 = 3
    private static let mute: Int32 = 7

    public static func send(_ control: SystemControl) {
        let keyCode: Int32
        switch control {
        case .brightnessDown: keyCode = brightnessDown
        case .brightnessUp: keyCode = brightnessUp
        case .volumeDown: keyCode = soundDown
        case .volumeUp: keyCode = soundUp
        case .mute: keyCode = mute
        }
        postAuxKey(keyCode, down: true)
        usleep(20_000)
        postAuxKey(keyCode, down: false)
    }

    /// Posts an NX system-defined aux-control event. These are the same key
    /// events the keyboard's brightness and volume keys produce.
    private static func postAuxKey(_ keyCode: Int32, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
        let keyState: Int32 = down ? 0x0a : 0x0b
        let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: Int((keyCode << 16) | (keyState << 8)),
            data2: -1
        )
        event?.cgEvent?.post(tap: .cghidEventTap)
    }
}
