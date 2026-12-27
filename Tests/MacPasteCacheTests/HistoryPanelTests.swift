import AppKit
import Core
@testable import MacPasteCache
import XCTest

/// Keyboard, size and messages of the real panel.
@MainActor
final class HistoryPanelTests: XCTestCase {
    private let writer = FakeWriter()

    private func withPanel(
        entries: Int,
        _ change: (SettingsModel) -> Void = { _ in },
        _ body: (HistoryPanel, HistoryViewModel, SettingsModel) throws -> Void
    ) throws {
        AccessibilityElement.enable()
        let settings = try SettingsModel.inMemory()
        settings.update(\.language, to: .english)
        settings.update(\.panelPlacement, to: .center)
        change(settings)
        let model = HistoryViewModel(writer: writer)
        for index in 0..<entries { model.record("Entry \(index)") }
        let panel = HistoryPanel(model: model, settings: settings)
        panel.show()
        defer { panel.dismiss() }
        try body(panel, model, settings)
    }

    private func height(rows: CGFloat, _ size: AppFontSize = .medium) -> CGFloat {
        rows * AppStyle(size).rowHeight + (rows - 1) * AppStyle.rowSpacing + 2 * AppStyle.panelPadding
    }

    private func shows(_ text: String, in panel: NSPanel) -> Bool {
        waitUntil {
            panel.contentView.map { AccessibilityElement(object: $0).all.contains { $0.text == text } } ?? false
        }
    }

    func testKeyboard() throws {
        try withPanel(entries: 3) { panel, model, _ in
            for (code, index) in [(125, 1), (125, 2), (125, 2), (126, 1)] {
                panel.sendEvent(try keyDown(code, in: panel))
                XCTAssertEqual(model.selectedIndex, index)
            }
            panel.sendEvent(try keyDown(36, "\r", in: panel))
            panel.sendEvent(try keyDown(76, "\u{3}", in: panel))
            XCTAssertEqual(writer.written, ["Entry 1", "Entry 1"], "Enter on both parts of the keyboard")
            XCTAssertTrue(panel.isVisible)
            panel.sendEvent(try keyDown(53, "\u{1b}", in: panel))
            XCTAssertFalse(panel.isVisible)
        }
    }

    private func scrollOffset(of panel: NSPanel) -> CGFloat {
        var views = panel.contentView.map { [$0] } ?? []
        while let view = views.popLast() {
            if let scrollView = view as? NSScrollView { return scrollView.contentView.bounds.minY }
            views += view.subviews
        }
        return -1
    }

    func testListScrollsToSelectedEntry() throws {
        try withPanel(entries: 60, { $0.update(\.visibleItemCount, to: 5) }) { panel, _, _ in
            XCTAssertTrue(shows("Entry 59", in: panel))
            XCTAssertEqual(scrollOffset(of: panel), 0)
            for _ in 0..<20 { panel.sendEvent(try keyDown(125, in: panel)) }
            XCTAssertTrue(waitUntil { scrollOffset(of: panel) > 0 })
            panel.dismiss()
            panel.show()
            XCTAssertTrue(waitUntil { scrollOffset(of: panel) == 0 }, "opens at the newest entry")
        }
    }

    func testCommandCommaIsLeftToMenu() throws {
        try withPanel(entries: 1) { panel, _, _ in
            XCTAssertFalse(panel.performKeyEquivalent(with: try keyDown(43, ",", modifiers: .command, in: panel)))
            XCTAssertTrue(panel.performKeyEquivalent(with: try keyDown(13, "w", modifiers: .command, in: panel)))
        }
    }

    func testLosingFocusClosesPanel() throws {
        try withPanel(entries: 1) { panel, _, _ in
            panel.resignKey()
            XCTAssertFalse(panel.isVisible)
        }
    }

    func testSizeFollowsSettings() throws {
        try withPanel(entries: 30, { $0.update(\.visibleItemCount, to: 5) }) { panel, _, settings in
            XCTAssertEqual(panel.frame.size, CGSize(width: AppStyle(.medium).panelWidth, height: height(rows: 5)))
            for size in AppFontSize.allCases {
                settings.update(\.fontSize, to: size)
                panel.dismiss()
                panel.show()
                XCTAssertEqual(
                    panel.frame.size,
                    CGSize(width: AppStyle(size).panelWidth, height: height(rows: 5, size)), size.rawValue
                )
            }
        }
    }

    func testOpenPanelGrowsWithNewEntry() throws {
        try withPanel(entries: 4) { panel, model, _ in
            XCTAssertEqual(panel.frame.height, height(rows: 4))
            model.record("new")
            XCTAssertEqual(panel.frame.height, height(rows: 5))
        }
    }

    func testMessages() throws {
        try withPanel(entries: 0) { panel, _, settings in
            XCTAssertTrue(shows(settings.localizer(.historyEmpty), in: panel))
            settings.setClipboardAccessDenied(true)
            XCTAssertTrue(shows(settings.localizer(.captureDenied), in: panel))
        }
        try withPanel(entries: 1) { panel, _, settings in
            writer.fails = true
            panel.sendEvent(try keyDown(36, "\r", in: panel))
            XCTAssertTrue(shows(settings.localizer(.writeFailed), in: panel))
            XCTAssertTrue(panel.isVisible)
        }
    }
}
