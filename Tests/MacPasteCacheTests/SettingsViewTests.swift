import AppKit
import Core
import Localization
@testable import MacPasteCache
import XCTest

/// Operates the real settings window through accessibility: every control must change its setting.
@MainActor
final class SettingsViewTests: XCTestCase {
    private let hotkey = FakeHotkey()
    private let loginItem = FakeLoginItem()
    private let pasteCommand = FakePasteCommand()
    private var history: HistoryViewModel!
    private var openedHistory = 0
    private var quits = 0

    private func withTab(
        _ tab: SettingsTab,
        prepare: (SettingsModel) -> Void = { _ in },
        _ body: (NSWindow, SettingsModel) throws -> Void
    ) throws {
        AccessibilityElement.enable()
        let model = try SettingsModel.inMemory(hotkey: hotkey, loginItem: loginItem, pasteCommand: pasteCommand)
        model.update(\.language, to: .english)
        model.activateHotkey()
        prepare(model)
        history = HistoryViewModel(writer: FakeWriter())
        history.record("entry")
        let window = SettingsWindow(content: SettingsView(
            model: model, history: history,
            showHistory: { [unowned self] in openedHistory += 1 },
            quit: { [unowned self] in quits += 1 },
            tab: tab
        ))
        window.orderFrontRegardless()
        defer { window.close() }
        XCTAssertTrue(waitUntil { find("Quit", in: window) != nil }, "the window has no content")
        try body(window, model)
    }

    private func elements(in window: NSWindow) -> [AccessibilityElement] {
        window.contentView.map { AccessibilityElement(object: $0).all } ?? []
    }

    private func find(_ text: String, role: String? = nil, in window: NSWindow) -> AccessibilityElement? {
        elements(in: window).first { $0.text == text && (role == nil || $0.role == role) }
    }

    private func shows(_ text: String, in window: NSWindow) -> Bool {
        waitUntil(timeout: 1) { find(text, in: window) != nil }
    }

    /// The control that follows a label.
    private func control(_ role: String, after label: String, in window: NSWindow) throws -> AccessibilityElement {
        let all = elements(in: window)
        let index = try XCTUnwrap(all.firstIndex { $0.text == label }, "no label \(label)")
        return try XCTUnwrap(all[index...].first { $0.role == role }, "no \(role) after \(label)")
    }

    private func press(_ text: String, in window: NSWindow) throws {
        try XCTUnwrap(find(text, role: "AXButton", in: window), "no button \(text)").press()
    }

    private func pick(_ option: String, from label: String, in window: NSWindow) throws {
        let element = try control("AXPopUpButton", after: label, in: window)
        let chooser = MenuChooser(title: option)
        element.press()
        XCTAssertTrue(waitUntil { chooser.titles != nil }, "\(label): the menu did not open")
        XCTAssertTrue(chooser.titles?.contains(option) == true, "\(label): \(chooser.titles ?? [])")
    }

    // MARK: - General

    func testSwitchesChangeSettings() throws {
        try withTab(.general) { window, model in
            try control("AXCheckBox", after: "Save copied text", in: window).press()
            XCTAssertTrue(waitUntil { model.settings.isCapturePaused })
            XCTAssertTrue(shows("Paused. New text is not saved.", in: window))
            try control("AXCheckBox", after: "Show this window at startup", in: window).press()
            XCTAssertTrue(waitUntil { !model.settings.showsWindowAtLaunch })
            try control("AXCheckBox", after: "Open at login", in: window).press()
            XCTAssertTrue(waitUntil { self.loginItem.status == .enabled })
        }
    }

    func testProblemsAreExplained() throws {
        pasteCommand.isAllowed = false
        loginItem.status = .requiresApproval
        try withTab(.general, prepare: { $0.setClipboardAccessDenied(true) }) { window, model in
            for key in [StringKey.captureDenied, .pasteNotAllowed, .launchApproval] {
                XCTAssertTrue(shows(model.localizer(key), in: window), key.rawValue)
            }
            let buttons = elements(in: window).filter {
                $0.role == "AXButton" && $0.text == model.localizer(.launchOpenSettings)
            }
            XCTAssertEqual(buttons.count, 2)
            buttons.forEach { $0.press() }
            XCTAssertTrue(waitUntil { self.pasteCommand.openedSettings == 1 && self.loginItem.openedSettings == 1 })
        }
    }

    func testLoginItemProblems() throws {
        loginItem.status = .unavailable
        try withTab(.general) { window, model in
            XCTAssertTrue(shows(model.localizer(.launchUnavailable), in: window))
            loginItem.status = .disabled
            loginItem.error = CocoaError(.fileNoSuchFile)
            model.setLaunchAtLogin(true)
            let error = try XCTUnwrap(model.loginItemError)
            XCTAssertTrue(shows(model.localizer(.launchFailed, error), in: window))
        }
    }

    func testPermissionsAreRefreshedOnReturnToApp() throws {
        pasteCommand.isAllowed = false
        try withTab(.general) { _, model in
            pasteCommand.isAllowed = true
            loginItem.status = .enabled
            // Repeated, because SwiftUI subscribes some time after the window has appeared.
            XCTAssertTrue(waitUntil {
                NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
                return model.isPasteAllowed && model.loginItemStatus == .enabled
            })
        }
    }

    func testHotkeyIsRecordedFromKeyboard() throws {
        try withTab(.general) { window, model in
            let start = model.hotkeyName
            try press(start, in: window)
            XCTAssertTrue(waitUntil { model.isRecordingHotkey })
            XCTAssertTrue(shows(model.localizer(.hotkeyRecording), in: window))
            NSApp.sendEvent(try keyDown(53, "\u{1b}", in: window))
            XCTAssertTrue(waitUntil { !model.isRecordingHotkey }, "Esc cancels")
            XCTAssertNil(model.hotkeyProblem, "Esc is not a wrong shortcut")
            XCTAssertEqual(hotkey.registered, .default)

            XCTAssertTrue(shows(start, in: window))
            try press(start, in: window)
            XCTAssertTrue(waitUntil { model.isRecordingHotkey })
            NSApp.sendEvent(try keyDown(8, "c", modifiers: [.control, .option], in: window))
            let recorded = Hotkey(keyCode: 8, modifiers: [.control, .option])
            XCTAssertTrue(waitUntil { model.settings.hotkey == recorded })
            XCTAssertEqual(hotkey.registered, recorded)

            let reset = model.localizer(.hotkeyReset)
            XCTAssertTrue(shows(reset, in: window))
            try press(reset, in: window)
            XCTAssertTrue(waitUntil { model.settings.hotkey == .default })
        }
    }

    func testRejectedHotkeyIsExplained() throws {
        try withTab(.general) { window, model in
            model.changeHotkey(to: Hotkey(keyCode: 9, modifiers: [.command]))
            XCTAssertTrue(shows(model.localizer(.hotkeyNotAllowed), in: window))
        }
    }

    // MARK: - History

    func testHistoryLimits() throws {
        try withTab(.history) { window, model in
            try pick("100", from: "Entries to keep", in: window)
            XCTAssertTrue(waitUntil { model.settings.historyLimit == 100 })
            try pick("100 KB", from: "Largest entry size", in: window)
            XCTAssertTrue(waitUntil { model.settings.maxEntryBytes == 100 * 1024 })
        }
    }

    func testClearingAsksFirst() throws {
        try withTab(.history) { window, model in
            let titles = [model.localizer(.cancel), model.localizer(.clearConfirm)]
            for (title, remaining) in zip(titles, [1, 0]) {
                // A sheet, a popover or a window of its own, depending on the macOS version.
                var question: (window: NSWindow, button: AccessibilityElement)?
                // Pressed again if nothing opens: SwiftUI ignores a press until it has
                // finished closing the previous question.
                for _ in 0..<10 where question == nil {
                    try press(model.localizer(.clear), in: window)
                    waitUntil(timeout: 1) {
                        for other in NSApp.windows where other.isVisible && other !== window {
                            if let button = self.find(title, role: "AXButton", in: other) {
                                question = (other, button)
                            }
                        }
                        return question != nil
                    }
                }
                XCTAssertEqual(history.entries.count, 1)
                let windows = NSApp.windows.filter(\.isVisible).map { "\(type(of: $0)) \($0.title)" }
                let (dialog, button) = try XCTUnwrap(question, "no button \(title) in \(windows)")
                button.press()
                XCTAssertTrue(waitUntil { !dialog.isVisible }, "\(title) does not close the question")
                XCTAssertTrue(waitUntil { self.history.entries.count == remaining }, title)
            }
            XCTAssertTrue(shows("Entries: 0", in: window))
        }
    }

    // MARK: - Appearance

    func testLanguageAndTheme() throws {
        try withTab(.appearance) { window, model in
            try pick("Dark", from: "Theme", in: window)
            XCTAssertTrue(waitUntil { model.settings.theme == .dark })
            try pick("Deutsch", from: "Language", in: window)
            XCTAssertTrue(waitUntil { model.settings.language == .german })
            XCTAssertTrue(shows("Beenden", in: window), "texts change at once")
        }
    }

    func testPanelSettings() throws {
        try withTab(.appearance) { window, model in
            try XCTUnwrap(find("Large", role: "AXRadioButton", in: window)).press()
            XCTAssertTrue(waitUntil { model.settings.fontSize == .large })
            let places: [(String, PanelPlacement)] = [
                ("Top left", .topLeft), ("Top", .top), ("Top right", .topRight),
                ("Left", .left), ("Center", .center), ("Right", .right),
                ("Bottom left", .bottomLeft), ("Bottom", .bottom), ("Bottom right", .bottomRight),
                ("At the pointer", .pointer),
            ]
            for (name, placement) in places {
                try press(name, in: window)
                XCTAssertTrue(waitUntil { model.settings.panelPlacement == placement }, name)
            }
            let custom = model.localizer(.placementCustom)
            XCTAssertNil(find(custom, in: window), "offered only after the panel was dragged")
            model.savePanelPosition(try XCTUnwrap(PanelPosition(x: 0.5, y: 0.5)))
            XCTAssertTrue(shows(custom, in: window))
        }
    }

    // MARK: - Help, About and the buttons below

    func testHelpNamesCurrentHotkey() throws {
        try withTab(.help) { window, model in
            XCTAssertTrue(elements(in: window).contains { $0.text?.contains(model.hotkeyName) == true })
        }
    }

    func testAboutLinksLeadToRepository() throws {
        try withTab(.about) { window, _ in
            let links = elements(in: window).filter { $0.role == "AXLink" }.compactMap(\.help)
            XCTAssertEqual(links.count, 3)
            for link in links {
                XCTAssertTrue(link.hasPrefix("https://github.com/ademediuk/mac-paste-cache#"), link)
            }
        }
    }

    func testButtonsBelowTabs() throws {
        try withTab(.about) { window, _ in
            try press("Open History", in: window)
            try press("Quit", in: window)
            XCTAssertTrue(waitUntil { self.openedHistory == 1 && self.quits == 1 })
        }
    }
}

/// Chooses an item in the next menu that opens. Newer macOS versions fill the menu of a
/// SwiftUI picker only then.
@MainActor
private final class MenuChooser: NSObject {
    private let title: String
    /// The titles in the menu, `nil` until it has opened.
    private(set) var titles: [String]?

    init(title: String) {
        self.title = title
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(menuOpened), name: NSMenu.didBeginTrackingNotification, object: nil
        )
    }

    @objc private func menuOpened(_ notification: Notification) {
        // The menu cannot be closed before its event loop runs.
        perform(#selector(choose), with: notification.object, afterDelay: 0.05, inModes: [.eventTracking, .common])
    }

    @objc private func choose(in menu: NSMenu) {
        titles = menu.items.map(\.title)
        let index = menu.indexOfItem(withTitle: title)
        if index >= 0 { menu.performActionForItem(at: index) }
        menu.cancelTracking()
    }
}
