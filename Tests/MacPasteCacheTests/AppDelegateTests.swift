import AppKit
import Core
import Localization
@testable import MacPasteCache
import XCTest

/// The whole app with replaced system parts: what a copy, a menu command or a setting leads to.
@MainActor
final class AppDelegateTests: XCTestCase {
    private var defaults: MemoryDefaults!
    private let monitor = FakeMonitor()
    private let writer = FakeWriter()
    private let hotkey = FakeHotkey()
    private let pasteCommand = FakePasteCommand()
    private var isClipboardDenied = false
    private var isAppActive = false
    private var quitAnswer = QuitAnswer(isConfirmed: false, isLastTime: false)
    private var quits = 0

    private func withApp(
        _ settings: AppSettings = AppSettings(showsWindowAtLaunch: false, language: .english),
        _ body: (AppDelegate) throws -> Void
    ) throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        defaults = try XCTUnwrap(MemoryDefaults(suiteName: "MacPasteCacheTests-memory"))
        SettingsStore(defaults: defaults).save(settings)
        let oldMenu = NSApp.mainMenu
        let app = AppDelegate(system: SystemServices(
            defaults: defaults,
            monitor: monitor,
            writer: writer,
            makeHotkey: { [hotkey] in
                hotkey.action = $0
                return hotkey
            },
            loginItem: FakeLoginItem(),
            pasteCommand: pasteCommand,
            isClipboardDenied: { [unowned self] in isClipboardDenied },
            isAppActive: { [unowned self] in isAppActive },
            activateApp: {},
            askToQuit: { [unowned self] _ in quitAnswer },
            terminate: { [unowned self] in quits += 1 }
        ))
        app.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        defer {
            app.panel?.dismiss()
            app.settingsWindow?.close()
            if let item = app.statusItem { NSStatusBar.system.removeStatusItem(item) }
            NSApp.mainMenu = oldMenu
            NSApp.appearance = nil
        }
        try body(app)
    }

    private func contents(_ app: AppDelegate) -> [String] {
        app.viewModel?.entries.map(\.content) ?? []
    }

    private func titles(_ app: AppDelegate) -> [String] {
        app.statusItem?.menu?.items.filter { !$0.isSeparatorItem }.map(\.title) ?? []
    }

    private func choose(_ title: String, in app: AppDelegate) throws {
        let menu = try XCTUnwrap(app.statusItem?.menu)
        let index = menu.indexOfItem(withTitle: title)
        XCTAssertGreaterThanOrEqual(index, 0, "no menu item \(title)")
        if index >= 0 { menu.performActionForItem(at: index) }
    }

    // MARK: - Saving

    func testOnlyAllowedTextIsSaved() throws {
        try withApp { app in
            app.settingsModel?.update(\.maxEntryBytes, to: 10_240)
            monitor.copy("text")
            monitor.copy("password", types: ["org.nspasteboard.ConcealedType"])
            monitor.copy("file.pdf", types: ["public.file-url"])
            monitor.copy("  \n")
            monitor.copy(String(repeating: "a", count: 10_241))
            monitor.copy(nil)
            monitor.copy("more")
            XCTAssertEqual(contents(app), ["more", "text"])
        }
    }

    func testCopiedTextIsNotStored() throws {
        try withApp { app in
            monitor.copy("private text")
            app.settingsModel?.update(\.theme, to: .dark)
            app.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
            XCTAssertFalse(defaults.values.isEmpty)
            XCTAssertFalse(defaults.values.values.contains { "\($0)".contains("private") })
        }
        try withApp { XCTAssertEqual(contents($0), [], "empty after a restart") }
    }

    func testPauseStopsWatchingClipboard() throws {
        try withApp { app in
            XCTAssertTrue(monitor.isRunning)
            try choose("Pause Saving", in: app)
            XCTAssertFalse(monitor.isRunning)
            XCTAssertTrue(titles(app).contains("Resume Saving"))
            XCTAssertEqual(app.statusItem?.button?.toolTip, "Mac Paste Cache\nPaused. New text is not saved.")

            try choose("Resume Saving", in: app)
            XCTAssertTrue(monitor.isRunning)
            XCTAssertTrue(titles(app).contains("Pause Saving"))
            XCTAssertEqual(app.statusItem?.button?.toolTip, "Mac Paste Cache\nRunning in the menu bar.")
        }
    }

    func testPauseSurvivesRestart() throws {
        try withApp(AppSettings(isCapturePaused: true, showsWindowAtLaunch: false)) { _ in
            XCTAssertFalse(monitor.isRunning)
        }
    }

    func testLimitAppliesAtLaunchAndAtOnce() throws {
        try withApp(AppSettings(historyLimit: 12, showsWindowAtLaunch: false)) { app in
            for index in 0..<15 { monitor.copy("\(index)") }
            XCTAssertEqual(contents(app).count, 12)
            app.settingsModel?.update(\.historyLimit, to: 10)
            XCTAssertEqual(contents(app).count, 10)
            XCTAssertEqual(contents(app).first, "14")
        }
    }

    func testBlockedClipboardWarningGoesAwayAfterSuccessfulRead() throws {
        isClipboardDenied = true
        try withApp { app in
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, true)
            monitor.copy(nil)
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, true, "no text proves nothing")
            monitor.copy("text")
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, false)
            monitor.copy(nil, isAccessDenied: true)
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, true)
        }
    }

    func testBlockedClipboardIsNoticedOnReturnToApp() throws {
        try withApp { app in
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, false)
            isClipboardDenied = true
            app.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
            XCTAssertEqual(app.settingsModel?.isClipboardAccessDenied, true)
        }
    }

    // MARK: - Pasting

    func testHotkeyOpensHistoryAndEnterPastes() throws {
        try withApp { app in
            monitor.copy("old")
            monitor.copy("new")
            let panel = try XCTUnwrap(app.panel)
            XCTAssertEqual(hotkey.registered, .default)
            hotkey.action()
            XCTAssertTrue(panel.isVisible)
            hotkey.action()
            XCTAssertFalse(panel.isVisible, "a second press closes the panel")

            hotkey.action()
            panel.sendEvent(try keyDown(125, in: panel))
            panel.sendEvent(try keyDown(36, "\r", in: panel))
            XCTAssertEqual(writer.written, ["old"])
            XCTAssertFalse(panel.isVisible)
            XCTAssertEqual(pasteCommand.sent, 1)
            XCTAssertEqual(pasteCommand.requests, 0)
        }
    }

    func testWithoutPermissionEntryIsCopiedAndAccessRequested() throws {
        pasteCommand.isAllowed = false
        try withApp { app in
            monitor.copy("text")
            app.viewModel?.confirmSelection()
            XCTAssertEqual(writer.written, ["text"])
            XCTAssertEqual([pasteCommand.sent, pasteCommand.requests], [0, 1])
        }
    }

    func testNothingIsPastedIntoOwnWindow() throws {
        isAppActive = true
        try withApp { app in
            monitor.copy("text")
            app.viewModel?.confirmSelection()
            XCTAssertEqual(writer.written, ["text"])
            XCTAssertEqual([pasteCommand.sent, pasteCommand.requests], [0, 0])
        }
    }

    // MARK: - Windows and menus

    func testWindowAtLaunch() throws {
        try withApp(AppSettings(showsWindowAtLaunch: true)) { app in
            XCTAssertEqual(app.settingsWindow?.isVisible, true)
        }
        try withApp { app in
            XCTAssertNil(app.settingsWindow)
            XCTAssertFalse(app.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
            XCTAssertEqual(app.settingsWindow?.isVisible, true, "opening the app again shows the window")
        }
    }

    func testWindowExplainsFailedHotkey() throws {
        hotkey.failures[Hotkey.default.keyCode] = .alreadyInUse
        try withApp { app in
            XCTAssertEqual(app.settingsWindow?.isVisible, true)
            XCTAssertEqual(app.settingsModel?.hotkeyProblem, .inUse(.default))
        }
    }

    func testMenuCommandsOpenWindows() throws {
        try withApp { app in
            XCTAssertEqual(titles(app), ["Open History", "Pause Saving", "Settings…", "Quit"])
            try choose("Open History", in: app)
            XCTAssertEqual(app.panel?.isVisible, true)
            app.panel?.dismiss()
            try choose("Settings…", in: app)
            XCTAssertEqual(app.settingsWindow?.isVisible, true)
        }
    }

    func testMenusFollowLanguage() throws {
        try withApp { app in
            app.settingsModel?.update(\.language, to: .russian)
            XCTAssertEqual(titles(app).last, "Выйти")
            XCTAssertEqual(NSApp.mainMenu?.items.first?.submenu?.items.map(\.keyEquivalent), [",", "w", "q", "c"])
            app.settingsModel?.update(\.language, to: .arabic)
            XCTAssertEqual(app.statusItem?.menu?.userInterfaceLayoutDirection, .rightToLeft)
        }
    }

    func testThemeIsApplied() throws {
        try withApp { app in
            for (theme, name) in [(AppTheme.dark, NSAppearance.Name.darkAqua), (.light, .aqua)] {
                app.settingsModel?.update(\.theme, to: theme)
                XCTAssertEqual(NSApp.appearance?.name, name)
            }
            app.settingsModel?.update(\.theme, to: .system)
            XCTAssertNil(NSApp.appearance)
        }
    }

    // MARK: - Quitting

    func testQuitMenuAsksFirst() throws {
        try withApp { app in
            try choose("Quit", in: app)
            XCTAssertEqual(quits, 0)
            quitAnswer = QuitAnswer(isConfirmed: true, isLastTime: false)
            try choose("Quit", in: app)
            XCTAssertEqual(quits, 1)
        }
    }

    func testTerminationReleasesHotkeyAndClipboard() throws {
        try withApp { app in
            app.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
            XCTAssertNil(hotkey.registered)
            XCTAssertFalse(monitor.isRunning)
        }
    }
}
