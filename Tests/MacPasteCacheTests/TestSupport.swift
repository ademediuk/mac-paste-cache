import AppKit
import Core
@testable import MacPasteCache
import Platform
import XCTest

/// Keeps values in memory, so that the tests leave no preferences file.
final class MemoryDefaults: UserDefaults {
    private(set) var values: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { values[key] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
}

@MainActor
final class FakeHotkey: HotkeyRegistering {
    var registered: Hotkey?
    /// Shortcuts that cannot be registered, and the reason.
    var failures: [UInt32: HotkeyError] = [:]
    var action: @MainActor () -> Void = {}

    func register(_ hotkey: Hotkey) throws {
        if let error = failures[hotkey.keyCode] { throw error }
        registered = hotkey
    }

    func unregister() { registered = nil }
}

@MainActor
final class FakeLoginItem: LoginItemControlling {
    var status = LoginItem.Status.disabled
    var error: Error?
    var openedSettings = 0

    func setEnabled(_ isEnabled: Bool) throws {
        if let error { throw error }
        status = isEnabled ? .enabled : .disabled
    }

    func openSystemSettings() { openedSettings += 1 }
}

@MainActor
final class FakePasteCommand: PasteCommanding {
    var isAllowed = true
    var sent = 0
    var requests = 0
    var openedSettings = 0

    func requestAccess() { requests += 1 }
    func openSystemSettings() { openedSettings += 1 }
    func send() { sent += 1 }
}

@MainActor
final class FakeWriter: ClipboardWriting {
    var fails = false
    var written: [String] = []

    func write(_ text: String) throws {
        if fails { throw ClipboardWriteError() }
        written.append(text)
    }
}

@MainActor
final class FakeMonitor: ClipboardMonitoring {
    private var onChange: (@MainActor (ClipboardSnapshot) -> Void)?
    var isRunning: Bool { onChange != nil }

    func start(onChange: @escaping @MainActor (ClipboardSnapshot) -> Void) { self.onChange = onChange }
    func stop() { onChange = nil }

    func copy(_ text: String?, types: Set<String> = [], isAccessDenied: Bool = false) {
        let types = types.union(["public.utf8-plain-text"])
        onChange?(ClipboardSnapshot(types: types, text: text, isAccessDenied: isAccessDenied))
    }
}

extension SettingsModel {
    static func inMemory(
        _ defaults: MemoryDefaults? = nil,
        hotkey: FakeHotkey? = nil,
        loginItem: FakeLoginItem? = nil,
        pasteCommand: FakePasteCommand? = nil
    ) throws -> SettingsModel {
        let defaults = try defaults ?? XCTUnwrap(MemoryDefaults(suiteName: "MacPasteCacheTests-memory"))
        return SettingsModel(
            store: SettingsStore(defaults: defaults),
            globalHotkey: hotkey ?? FakeHotkey(),
            loginItem: loginItem ?? FakeLoginItem(),
            pasteCommand: pasteCommand ?? FakePasteCommand()
        )
    }
}

@MainActor
func keyDown(_ code: Int, _ characters: String = "", modifiers: NSEvent.ModifierFlags = [], in window: NSWindow) throws -> NSEvent {
    try XCTUnwrap(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: modifiers,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
        characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code)
    ))
}

/// Lets SwiftUI update until `condition` holds. The result still has to be checked.
@MainActor
@discardableResult
func waitUntil(timeout: TimeInterval = 3, _ condition: () -> Bool) -> Bool {
    let end = Date(timeIntervalSinceNow: timeout)
    while !condition(), Date() < end {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
    }
    return condition()
}
