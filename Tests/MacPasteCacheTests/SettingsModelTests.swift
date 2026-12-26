import Core
@testable import MacPasteCache
import Platform
import XCTest

@MainActor
final class SettingsModelTests: XCTestCase {
    func testChangingHotkeyEndsRecording() throws {
        // Nothing is saved here, so no preferences file is created.
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "MacPasteCacheTests-readonly"))
        let hotkey = GlobalHotkey {}
        defer { hotkey.unregister() }
        let model = SettingsModel(
            store: SettingsStore(defaults: defaults),
            globalHotkey: hotkey,
            loginItem: LoginItem(),
            pasteCommand: PasteCommand()
        )
        model.startRecordingHotkey()
        XCTAssertTrue(model.isRecordingHotkey)
        model.changeHotkey(to: Hotkey(keyCode: 9, modifiers: [.command]))
        XCTAssertFalse(model.isRecordingHotkey)
        XCTAssertEqual(model.hotkeyProblem, .notAllowed)
    }
}
