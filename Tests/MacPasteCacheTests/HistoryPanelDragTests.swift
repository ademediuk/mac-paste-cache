import AppKit
import Core
@testable import MacPasteCache
import Platform
import XCTest

/// Sends mouse events to a real panel. The user's pointer is not moved.
@MainActor
final class HistoryPanelDragTests: XCTestCase {
    private final class Writer: ClipboardWriting {
        var written: [String] = []
        func write(_ text: String) throws { written.append(text) }
    }

    /// Keeps values in memory, so that the test leaves no preferences file.
    private final class MemoryDefaults: UserDefaults {
        private var values: [String: Any] = [:]
        override func object(forKey key: String) -> Any? { values[key] }
        override func string(forKey key: String) -> String? { values[key] as? String }
        override func set(_ value: Any?, forKey key: String) { values[key] = value }
        override func set(_ value: Int, forKey key: String) { values[key] = value }
        override func set(_ value: Bool, forKey key: String) { values[key] = value }
    }

    private let writer = Writer()
    private var pointer = CGPoint.zero

    private func makePanel() throws -> (HistoryPanel, SettingsModel) {
        NSApplication.shared.setActivationPolicy(.accessory)
        let settings = SettingsModel(
            store: SettingsStore(defaults: try XCTUnwrap(MemoryDefaults(suiteName: "MacPasteCacheTests-memory"))),
            globalHotkey: GlobalHotkey {},
            loginItem: LoginItem(),
            pasteCommand: PasteCommand()
        )
        let model = HistoryViewModel(writer: writer)
        for index in 0..<5 { model.record("Entry \(index)") }
        let panel = HistoryPanel(model: model, settings: settings)
        panel.mouseLocation = { [unowned self] in pointer }
        pointer = CGPoint(x: try XCTUnwrap(NSScreen.main).frame.midX, y: try XCTUnwrap(NSScreen.main).frame.midY)
        panel.show()
        wait()
        return (panel, settings)
    }

    private func wait() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    }

    private func send(_ type: NSEvent.EventType, to panel: NSPanel, at screenPoint: CGPoint) throws {
        pointer = screenPoint
        panel.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
            with: type,
            location: panel.convertPoint(fromScreen: screenPoint),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        )))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
    }

    func testDragMovesPanelAndRemembersPlace() throws {
        let (panel, settings) = try makePanel()
        defer { panel.dismiss() }
        let before = panel.frame
        let start = CGPoint(x: before.midX, y: before.midY)

        try send(.leftMouseDown, to: panel, at: start)
        try send(.leftMouseDragged, to: panel, at: CGPoint(x: start.x + 40, y: start.y - 20))
        try send(.leftMouseDragged, to: panel, at: CGPoint(x: start.x + 90, y: start.y - 60))
        try send(.leftMouseUp, to: panel, at: CGPoint(x: start.x + 90, y: start.y - 60))
        wait()

        XCTAssertEqual(panel.frame, before.offsetBy(dx: 90, dy: -60))
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(writer.written, [], "a drag must not choose an entry")
        XCTAssertEqual(settings.settings.panelPlacement, .custom)

        panel.dismiss()
        panel.show()
        XCTAssertEqual(panel.frame, before.offsetBy(dx: 90, dy: -60))
    }

    func testClickWithSmallMovementChoosesEntry() throws {
        let (panel, settings) = try makePanel()
        defer { panel.dismiss() }
        let before = panel.frame
        let start = CGPoint(x: before.midX, y: before.midY)

        try send(.leftMouseDown, to: panel, at: start)
        try send(.leftMouseDragged, to: panel, at: CGPoint(x: start.x + 2, y: start.y))
        try send(.leftMouseUp, to: panel, at: CGPoint(x: start.x + 2, y: start.y))
        wait()

        XCTAssertEqual(writer.written, ["Entry 2"])
        XCTAssertEqual(panel.frame, before)
        XCTAssertEqual(settings.settings.panelPlacement, .center)
    }

    private final class QuitTarget: NSObject {
        var count = 0
        @objc func quit() { count += 1 }
    }

    func testCommandQInPanelDoesNotReachMainMenu() throws {
        let (panel, _) = try makePanel()
        let target = QuitTarget()
        let item = NSMenuItem(title: "Quit", action: #selector(QuitTarget.quit), keyEquivalent: "q")
        item.target = target
        let root = NSMenuItem()
        root.submenu = NSMenu()
        root.submenu?.addItem(item)
        let oldMenu = NSApp.mainMenu
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(root)
        defer {
            NSApp.mainMenu = oldMenu
            panel.dismiss()
        }
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
            characters: "q", charactersIgnoringModifiers: "q", isARepeat: false, keyCode: 12
        ))
        NSApp.sendEvent(event)
        XCTAssertEqual(target.count, 0)
        XCTAssertTrue(panel.isVisible)
    }

    func testClickWorksAfterDrag() throws {
        let (panel, _) = try makePanel()
        defer { panel.dismiss() }
        var point = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        try send(.leftMouseDown, to: panel, at: point)
        point.x += 50
        try send(.leftMouseDragged, to: panel, at: point)
        try send(.leftMouseUp, to: panel, at: point)
        try send(.leftMouseDown, to: panel, at: point)
        try send(.leftMouseUp, to: panel, at: point)
        wait()
        XCTAssertEqual(writer.written, ["Entry 2"])
    }
}
