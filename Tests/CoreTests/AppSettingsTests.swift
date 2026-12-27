import Core
import XCTest

@MainActor
final class AppSettingsTests: XCTestCase {
    /// macOS keeps an empty preferences file for each suite, so the names must not be random.
    private func withDefaults(test: String = #function, _ body: (UserDefaults) -> Void) throws {
        let suite = "MacPasteCacheTests-\(test.dropLast(2))"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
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
                confirmsQuit: false,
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

    func testPanelOpensAtPointerUnlessAnotherPlaceWasSaved() throws {
        try withDefaults { defaults in
            let store = SettingsStore(defaults: defaults)
            XCTAssertEqual(store.load().panelPlacement, .pointer)
            store.save(AppSettings(panelPlacement: .center))
            XCTAssertEqual(store.load().panelPlacement, .center)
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
        let suite = "MacPasteCacheTests-testOnlySettingsAreStored"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        SettingsStore(defaults: defaults).save(AppSettings(
            language: .english,
            panelPosition: PanelPosition(x: 0, y: 0)
        ))
        XCTAssertEqual(Set((defaults.persistentDomain(forName: suite) ?? [:]).keys), [
            "hotkeyCode", "hotkeyModifiers", "historyLimit", "maxEntryBytes", "isCapturePaused",
            "showsWindowAtLaunch", "confirmsQuit", "language", "theme", "fontSize", "panelPlacement", "visibleItemCount",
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

    func testSizesAreClampedOnChange() {
        var settings = AppSettings()
        settings.maxEntryBytes = 0
        XCTAssertEqual(settings.maxEntryBytes, AppSettings.entrySizeRange.lowerBound)
        settings.maxEntryBytes = .max
        XCTAssertEqual(settings.maxEntryBytes, AppSettings.entrySizeRange.upperBound)
        settings.visibleItemCount = 0
        XCTAssertEqual(settings.visibleItemCount, 3)
        settings.visibleItemCount = 100
        XCTAssertEqual(settings.visibleItemCount, 20)
    }

    func testLanguageNames() throws {
        XCTAssertEqual(Set(AppLanguage.allCases.map(\.nativeName)).count, AppLanguage.allCases.count)
        for language in AppLanguage.allCases {
            let expected = Locale(identifier: language.rawValue).localizedString(forIdentifier: language.rawValue)
            // Only the start: macOS writes some names differently, e.g. "中文（简体）".
            let start = String(try XCTUnwrap(expected).prefix(2)).lowercased()
            XCTAssertTrue(language.nativeName.lowercased().contains(start), language.rawValue)
        }
        XCTAssertEqual(AppLanguage.allCases.filter(\.isRightToLeft), [.arabic])
    }
}
