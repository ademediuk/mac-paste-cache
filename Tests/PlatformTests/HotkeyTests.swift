import AppKit
import Carbon.HIToolbox
import Core
@testable import Platform
import XCTest

@MainActor
final class HotkeyTests: XCTestCase {
    /// Registered for a moment, so it must be a shortcut that nobody uses.
    private let unusual = Hotkey(keyCode: UInt32(kVK_F19), modifiers: [.control, .option, .shift, .command])

    func testTakenHotkeyIsReportedUntilReleased() throws {
        let first = GlobalHotkey {}
        let second = GlobalHotkey {}
        defer {
            first.unregister()
            second.unregister()
        }
        try first.register(unusual)
        XCTAssertNoThrow(try first.register(unusual), "registering again changes nothing")
        XCTAssertThrowsError(try second.register(unusual)) {
            XCTAssertEqual($0 as? HotkeyError, .alreadyInUse)
        }
        first.unregister()
        XCTAssertNoThrow(try second.register(unusual))
    }

    func testMacOSShortcutIsReported() throws {
        var result: Unmanaged<CFArray>?
        XCTAssertEqual(CopySymbolicHotKeys(&result), noErr)
        let shortcuts = result?.takeRetainedValue() as? [[String: Any]] ?? []
        let masks: [(Int, HotkeyModifiers)] = [
            (controlKey, .control), (optionKey, .option), (shiftKey, .shift), (cmdKey, .command),
        ]
        let enabled = shortcuts.compactMap { shortcut -> Hotkey? in
            guard shortcut[kHISymbolicHotKeyEnabled] as? Bool == true,
                  let code = shortcut[kHISymbolicHotKeyCode] as? Int, (0..<128).contains(code),
                  let mask = shortcut[kHISymbolicHotKeyModifiers] as? Int
            else { return nil }
            return Hotkey(
                keyCode: UInt32(code),
                modifiers: HotkeyModifiers(masks.filter { mask & $0.0 != 0 }.map(\.1))
            )
        }
        if enabled.isEmpty { throw XCTSkip("no macOS shortcut is enabled") }
        for shortcut in enabled {
            XCTAssertThrowsError(try GlobalHotkey {}.register(shortcut), "\(shortcut)") {
                XCTAssertEqual($0 as? HotkeyError, .alreadyInUse)
            }
        }
    }

    func testOnlyPressedHotkeyRunsItsAction() async throws {
        var pressed: [String] = []
        let first = GlobalHotkey { pressed.append("first") }
        let second = GlobalHotkey { pressed.append("second") }
        defer {
            first.unregister()
            second.unregister()
        }
        try first.register(unusual)
        try second.register(Hotkey(keyCode: UInt32(kVK_F18), modifiers: unusual.modifiers))
        // The ids are private and grow with every hotkey, so a range that surely has both is sent.
        for id in UInt32(1)...5000 { try send(signature: 0x4D50_4368, id: id) }
        try send(signature: 0, id: 1)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(pressed.sorted(), ["first", "second"])
    }

    /// Delivers the event inside this process only.
    private func send(signature: OSType, id: UInt32) throws {
        var event: EventRef?
        XCTAssertEqual(CreateEvent(
            nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, EventAttributes(kEventAttributeNone), &event
        ), noErr)
        var hotKeyID = EventHotKeyID(signature: signature, id: id)
        SetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
            MemoryLayout<EventHotKeyID>.size, &hotKeyID
        )
        SendEventToEventTarget(try XCTUnwrap(event), GetApplicationEventTarget())
        ReleaseEvent(event)
    }

    func testNames() {
        func name(_ code: Int, _ modifiers: HotkeyModifiers = [.command, .shift]) -> String {
            HotkeyFormatter.string(for: Hotkey(keyCode: UInt32(code), modifiers: modifiers), spaceName: "Space")
        }
        XCTAssertEqual(name(kVK_Space), "⇧⌘Space")
        XCTAssertEqual(name(kVK_LeftArrow, [.control, .option]), "⌃⌥←")
        XCTAssertEqual(name(kVK_F5), "⇧⌘F5")
        XCTAssertEqual(name(kVK_ANSI_1), "⇧⌘" + (KeyboardLayout.character(for: UInt32(kVK_ANSI_1)) ?? "?"))
        XCTAssertEqual(name(127), "⇧⌘#127", "a key without a name")
    }

    func testHotkeyFromKeyEvent() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.control, .option, .shift, .command, .capsLock],
            timestamp: 0, windowNumber: 0, context: nil,
            characters: "v", charactersIgnoringModifiers: "v", isARepeat: false, keyCode: 9
        ))
        XCTAssertEqual(Hotkey(event: event), Hotkey(keyCode: 9, modifiers: [.control, .option, .shift, .command]))
    }

    func testLoginItemNeedsAppBundle() {
        XCTAssertEqual(LoginItem().status, .unavailable)
    }
}
