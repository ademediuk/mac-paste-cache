import Carbon.HIToolbox
import Core
import Foundation

public enum HotkeyError: Error, Equatable {
    /// Taken by another app or by a macOS shortcut from System Settings.
    case alreadyInUse
    case system(OSStatus)
}

@MainActor
public protocol HotkeyRegistering: AnyObject {
    /// On failure the previous registration is kept.
    func register(_ hotkey: Hotkey) throws
    func unregister()
}

/// A system-wide shortcut registered through Carbon, which still is the only
/// public API for global hotkeys that needs no Accessibility permission.
@MainActor
public final class GlobalHotkey: HotkeyRegistering {
    /// Kept alive while the event handler is installed; the C callback reads it.
    private final class Context: Sendable {
        let id: UInt32
        let action: @MainActor @Sendable () -> Void

        init(id: UInt32, action: @escaping @MainActor @Sendable () -> Void) {
            self.id = id
            self.action = action
        }
    }

    private static var nextID: UInt32 = 1

    private let context: Context
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var registered: Hotkey?

    public init(action: @escaping @MainActor @Sendable () -> Void) {
        context = Context(id: Self.nextID, action: action)
        Self.nextID += 1
    }

    public func register(_ hotkey: Hotkey) throws {
        if hotKeyRef != nil, registered == hotkey { return }
        if Self.isSystemShortcut(hotkey) { throw HotkeyError.alreadyInUse }

        if handlerRef == nil {
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            var ref: EventHandlerRef?
            let status = InstallEventHandler(
                GetApplicationEventTarget(),
                hotkeyEventHandler,
                1,
                &eventType,
                Unmanaged.passUnretained(context).toOpaque(),
                &ref
            )
            guard status == noErr else { throw HotkeyError.system(status) }
            handlerRef = ref
        }

        var newRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.modifiers.carbonMask,
            EventHotKeyID(signature: hotkeySignature, id: context.id),
            GetApplicationEventTarget(),
            // Without this option Carbon never reports a conflict with another app.
            OptionBits(kEventHotKeyExclusive),
            &newRef
        )
        switch status {
        case noErr:
            if let old = hotKeyRef { UnregisterEventHotKey(old) }
            hotKeyRef = newRef
            registered = hotkey
        case OSStatus(eventHotKeyExistsErr):
            throw HotkeyError.alreadyInUse
        default:
            throw HotkeyError.system(status)
        }
    }

    public func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        registered = nil
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
    }

    /// Enabled shortcuts from System Settings, e.g. ⌘Space, win over app hotkeys silently.
    private static func isSystemShortcut(_ hotkey: Hotkey) -> Bool {
        var result: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&result) == noErr,
              let shortcuts = result?.takeRetainedValue() as? [[String: Any]]
        else { return false }
        let relevant = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        return shortcuts.contains { shortcut in
            guard shortcut[kHISymbolicHotKeyEnabled] as? Bool == true,
                  let code = shortcut[kHISymbolicHotKeyCode] as? Int,
                  let modifiers = shortcut[kHISymbolicHotKeyModifiers] as? Int
            else { return false }
            return code == Int(hotkey.keyCode)
                && UInt32(truncatingIfNeeded: modifiers) & relevant == hotkey.modifiers.carbonMask
        }
    }

    deinit {
        // Carbon refs are plain pointers; releasing them here is safe from any thread.
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }

    nonisolated fileprivate static func handle(event: EventRef?, userData: UnsafeMutableRawPointer?) -> OSStatus {
        guard let event, let userData else { return OSStatus(eventNotHandledErr) }
        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr else { return status }

        let context = Unmanaged<Context>.fromOpaque(userData).takeUnretainedValue()
        guard hotKeyID.signature == hotkeySignature, hotKeyID.id == context.id else {
            return OSStatus(eventNotHandledErr)
        }
        let action = context.action
        Task { @MainActor in action() }
        return noErr
    }
}

private extension HotkeyModifiers {
    var carbonMask: UInt32 {
        var mask = 0
        if contains(.control) { mask |= controlKey }
        if contains(.option) { mask |= optionKey }
        if contains(.shift) { mask |= shiftKey }
        if contains(.command) { mask |= cmdKey }
        return UInt32(mask)
    }
}

/// "MPCh", identifies this app's hotkeys in Carbon events.
private let hotkeySignature: OSType = 0x4D50_4368

private func hotkeyEventHandler(
    _ callRef: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    GlobalHotkey.handle(event: event, userData: userData)
}
