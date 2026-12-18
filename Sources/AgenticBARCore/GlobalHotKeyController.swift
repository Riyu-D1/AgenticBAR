import Carbon.HIToolbox
import Foundation

private let agenticBARHotKeySignature: OSType = 0x41424152 // 'ABAR'

private func agenticBARHotKeyEventHandler(
    _ nextHandler: EventHandlerRef?,
    _ eventReference: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData, let eventReference else { return OSStatus(eventNotHandledErr) }
    let controller = Unmanaged<GlobalHotKeyController>.fromOpaque(userData).takeUnretainedValue()
    var pressedID = EventHotKeyID()
    let status = GetEventParameter(
        eventReference,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &pressedID
    )
    guard status == noErr, pressedID.signature == agenticBARHotKeySignature, pressedID.id == 1 else {
        return OSStatus(eventNotHandledErr)
    }
    controller.onHotKey?()
    return noErr
}

/// Registers the fallback shortcut with Carbon's hot-key manager. Unlike an
/// event tap, RegisterEventHotKey does not require Accessibility or Input
/// Monitoring permission and does not interfere with the native Control Strip.
public final class GlobalHotKeyController {
    public var onHotKey: (() -> Void)?

    private let hotKey: GlobalHotKey
    private var hotKeyReference: EventHotKeyRef?
    private var eventHandlerReference: EventHandlerRef?

    public init(hotKey: GlobalHotKey) {
        self.hotKey = hotKey
    }

    @discardableResult
    public func start() -> Bool {
        stop()

        var eventType = EventTypeSpec(
            eventClass: UInt32(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()

        var handlerReference: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            agenticBARHotKeyEventHandler,
            1,
            &eventType,
            userData,
            &handlerReference
        )
        guard installStatus == noErr, let handlerReference else { return false }
        eventHandlerReference = handlerReference

        let hotKeyID = EventHotKeyID(signature: agenticBARHotKeySignature, id: 1)
        var reference: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            hotKey.keyCode,
            hotKey.modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &reference
        )
        guard registerStatus == noErr, let reference else {
            RemoveEventHandler(handlerReference)
            eventHandlerReference = nil
            return false
        }
        hotKeyReference = reference
        return true
    }

    public func stop() {
        if let hotKeyReference {
            UnregisterEventHotKey(hotKeyReference)
            self.hotKeyReference = nil
        }
        if let eventHandlerReference {
            RemoveEventHandler(eventHandlerReference)
            self.eventHandlerReference = nil
        }
    }

    deinit {
        stop()
    }
}
