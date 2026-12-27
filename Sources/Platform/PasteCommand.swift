import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
public protocol PasteCommanding: AnyObject {
    var isAllowed: Bool { get }
    func requestAccess()
    func openSystemSettings()
    func send()
}

/// Presses ⌘V for the user in the app that has the keyboard focus.
/// macOS allows this only with the Accessibility permission.
@MainActor
public final class PasteCommand: PasteCommanding {
    /// The window behind the panel needs a moment to get the keyboard back.
    private static let focusDelay: TimeInterval = 0.1

    public init() {}

    public var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the system's request. macOS shows it only while the app is not allowed.
    public func requestAccess() {
        // The value of kAXTrustedCheckOptionPrompt, a global variable that is not concurrency-safe.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    public func openSystemSettings() {
        let page = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: page) { NSWorkspace.shared.open(url) }
    }

    public func send() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.focusDelay) {
            for event in Self.events() { event.post(tap: .cghidEventTap) }
        }
    }

    /// Key down and key up. The flags are set explicitly, so that modifier keys the user
    /// still holds do not change the shortcut.
    nonisolated static func events() -> [CGEvent] {
        let source = CGEventSource(stateID: .privateState)
        let key = CGKeyCode(KeyboardLayout.keyCode(forCommand: "V") ?? UInt32(kVK_ANSI_V))
        return [true, false].compactMap { isDown in
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            event?.flags = .maskCommand
            return event
        }
    }
}
