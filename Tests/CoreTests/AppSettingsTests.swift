import Core
import XCTest

@MainActor
final class AppSettingsTests: XCTestCase {
    private func withDefaults(_ body: (UserDefaults) -> Void) throws {
        let suite = "MacPasteCacheTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    func testEmptyStoreGivesDefaults() throws {
        try withDefaults { defaults in
            XCTAssertEqual(SettingsStore(defaults: defaults).load(), AppSettings())
        }
    }

    func testSavedSettingsAreLoaded() throws {
        try withDefaults { defaults in
            let settings = AppSettings(
                hotkey: Hotkey(keyCode: 8, modifiers: [.command, .shift]),
                historyLimit: 50,
                maxEntryBytes: 10_240,
                isCapturePaused: true,
                showsWindowAtLaunch: false,
                language: .arabic,
                theme: .dark,
                fontSize: .large,
                panelPlacement: .custom,
                panelPosition: PanelPosition(x: 0.25, y: 0.5),
                visibleItemCount: 7
            )
            SettingsStore(defaults: defaults).save(settings)
            XCTAssertEqual(SettingsStore(defaults: defaults).load(), settings)
        }
    }

    func testInvalidStoredValuesAreCorrected() throws {
        try withDefaults { defaults in
            defaults.set(-5, forKey: "historyLimit")
            defaults.set("big", forKey: "maxEntryBytes")
            defaults.set(-1, forKey: "hotkeyCode")
            defaults.set(1, forKey: "hotkeyModifiers")
            let settings = SettingsStore(defaults: defaults).load()
            XCTAssertEqual(settings.historyLimit, 10)
            XCTAssertEqual(settings.maxEntryBytes, CapturePolicy.defaultMaxBytes)
            XCTAssertEqual(settings.hotkey, .default)
        }
    }

    func testSystemLanguageCanBeRestored() throws {
        try withDefaults { defaults in
            let store = SettingsStore(defaults: defaults)
            store.save(AppSettings(language: .german))
            store.save(AppSettings(language: nil))
            XCTAssertNil(store.load().language)
        }
    }

    func testInvalidPanelPositionIsIgnored() throws {
        try withDefaults { defaults in
            defaults.set(1.5, forKey: "panelPositionX")
            defaults.set(0.5, forKey: "panelPositionY")
            XCTAssertNil(SettingsStore(defaults: defaults).load().panelPosition)
        }
    }

    func testUnknownChoicesFallBack() throws {
        try withDefaults { defaults in
            for key in ["language", "theme", "fontSize", "panelPlacement"] {
                defaults.set("unknown", forKey: key)
            }
            defaults.set(99, forKey: "visibleItemCount")
            XCTAssertEqual(SettingsStore(defaults: defaults).load(), AppSettings(visibleItemCount: 20))
        }
    }

    /// Guards the memory-only history: a new key here needs a deliberate decision.
    func testOnlySettingsAreStored() throws {
        let suite = "MacPasteCacheTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        SettingsStore(defaults: defaults).save(AppSettings(
            language: .english,
            panelPosition: PanelPosition(x: 0, y: 0)
        ))
        XCTAssertEqual(Set((defaults.persistentDomain(forName: suite) ?? [:]).keys), [
            "hotkeyCode", "hotkeyModifiers", "historyLimit", "maxEntryBytes", "isCapturePaused",
            "showsWindowAtLaunch", "language", "theme", "fontSize", "panelPlacement", "visibleItemCount",
            "panelPositionX", "panelPositionY",
        ])
    }

    func testLimitIsClampedOnChange() {
        var settings = AppSettings()
        settings.historyLimit = 5000
        XCTAssertEqual(settings.historyLimit, 1000)
    }

    func testAllowedHotkeys() {
        func allowed(_ modifiers: HotkeyModifiers) -> Bool {
            Hotkey(keyCode: 9, modifiers: modifiers).isAllowed
        }
        XCTAssertTrue(allowed([.control, .option]))
        // Otherwise the settings would replace the default with itself.
        XCTAssertTrue(Hotkey.default.isAllowed)
        XCTAssertTrue(allowed([.command, .shift]))
        XCTAssertFalse(allowed([]))
        XCTAssertFalse(allowed([.command]), "⌘V belongs to the system")
        XCTAssertFalse(allowed([.option, .shift]), "types characters")
    }

    func testModifierSymbolsUseMenuOrder() {
        XCTAssertEqual(HotkeyModifiers([.command, .shift, .option, .control]).symbols, "⌃⌥⇧⌘")
    }
}
