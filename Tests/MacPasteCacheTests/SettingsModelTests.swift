import Core
@testable import MacPasteCache
import Platform
import XCTest

@MainActor
final class SettingsModelTests: XCTestCase {
    private let hotkey = FakeHotkey()
    private let loginItem = FakeLoginItem()
    private let pasteCommand = FakePasteCommand()
    private let other = Hotkey(keyCode: 8, modifiers: [.control, .option])

    private func makeModel(_ defaults: MemoryDefaults? = nil) throws -> SettingsModel {
        let model = try SettingsModel.inMemory(
            defaults, hotkey: hotkey, loginItem: loginItem, pasteCommand: pasteCommand
        )
        model.update(\.language, to: .english)
        model.activateHotkey()
        return model
    }

    // MARK: - Hotkey

    func testRecordedHotkeyIsUsedAndSaved() throws {
        let defaults = try XCTUnwrap(MemoryDefaults(suiteName: "MacPasteCacheTests-memory"))
        let model = try makeModel(defaults)
        model.startRecordingHotkey()
        XCTAssertNil(hotkey.registered, "pressing the old shortcut must be recorded, not open the panel")
        model.changeHotkey(to: other)
        XCTAssertFalse(model.isRecordingHotkey)
        XCTAssertEqual(hotkey.registered, other)
        XCTAssertEqual(try SettingsModel.inMemory(defaults).settings.hotkey, other)
    }

    func testCancelledRecordingRestoresHotkey() throws {
        let model = try makeModel()
        model.startRecordingHotkey()
        model.cancelRecordingHotkey()
        XCTAssertFalse(model.isRecordingHotkey)
        XCTAssertEqual(hotkey.registered, .default)
    }

    func testUnusableHotkeysKeepPreviousOne() throws {
        let model = try makeModel()
        hotkey.failures = [8: .alreadyInUse, 7: .system(-1)]
        let cases: [(Hotkey, HotkeyProblem, String)] = [
            (Hotkey(keyCode: 9, modifiers: [.command]), .notAllowed,
             "Use at least two modifier keys, including ⌃ or ⌘."),
            (Hotkey(keyCode: 8, modifiers: [.control, .command]),
             .inUse(Hotkey(keyCode: 8, modifiers: [.control, .command])), "in use by macOS or another app."),
            (Hotkey(keyCode: 7, modifiers: [.control, .command]),
             .failed(Hotkey(keyCode: 7, modifiers: [.control, .command])), "Could not enable ⌃⌘"),
        ]
        for (candidate, problem, message) in cases {
            model.startRecordingHotkey()
            model.changeHotkey(to: candidate)
            XCTAssertFalse(model.isRecordingHotkey)
            XCTAssertEqual(model.hotkeyProblem, problem)
            XCTAssertTrue(model.message(for: problem).contains(message), model.message(for: problem))
            XCTAssertEqual(hotkey.registered, .default)
            XCTAssertEqual(model.settings.hotkey, .default)
        }
        model.changeHotkey(to: Hotkey(keyCode: 6, modifiers: [.control, .command]))
        XCTAssertNil(model.hotkeyProblem, "a working shortcut clears the message")
    }

    func testHotkeyNameKeepsOrderInRightToLeftText() throws {
        let model = try makeModel()
        XCTAssertTrue(model.hotkeyName.hasPrefix("⇧⌘"))
        model.update(\.language, to: .arabic)
        XCTAssertTrue(model.hotkeyName.hasPrefix("\u{2066}⇧⌘"))
        XCTAssertTrue(model.hotkeyName.hasSuffix("\u{2069}"))
    }

    // MARK: - System permissions

    func testLoginItem() throws {
        let model = try makeModel()
        model.setLaunchAtLogin(true)
        XCTAssertEqual(model.loginItemStatus, .enabled)
        loginItem.error = CocoaError(.fileNoSuchFile)
        model.setLaunchAtLogin(false)
        XCTAssertEqual(model.loginItemStatus, .enabled, "shows the real state")
        XCTAssertNotNil(model.loginItemError)
        loginItem.error = nil
        model.setLaunchAtLogin(false)
        XCTAssertEqual(model.loginItemStatus, .disabled)
        XCTAssertNil(model.loginItemError)

        loginItem.status = .requiresApproval
        model.refreshLoginItem()
        XCTAssertEqual(model.loginItemStatus, .requiresApproval)
    }

    func testPastePermissionIsRefreshed() throws {
        pasteCommand.isAllowed = false
        let model = try makeModel()
        XCTAssertFalse(model.isPasteAllowed)
        model.openPasteSettings()
        XCTAssertEqual([pasteCommand.requests, pasteCommand.openedSettings], [1, 1])
        pasteCommand.isAllowed = true
        model.paste()
        XCTAssertTrue(model.isPasteAllowed)
        XCTAssertEqual(pasteCommand.sent, 1)
    }

    // MARK: - Settings

    func testChangesAreReportedOnce() throws {
        let model = try makeModel()
        var changes = 0
        model.onChange = { _ in changes += 1 }
        model.update(\.theme, to: .dark)
        model.update(\.theme, to: .dark)
        XCTAssertEqual(changes, 1)
    }

    func testLanguageChangesTextsAtOnce() throws {
        let model = try makeModel()
        XCTAssertEqual(model.localizer(.quit), "Quit")
        model.update(\.language, to: .german)
        XCTAssertEqual(model.localizer(.quit), "Beenden")
    }
}
