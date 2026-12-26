import Core
@testable import MacPasteCache
import XCTest

@MainActor
final class HistoryViewModelTests: XCTestCase {
    private final class Writer: ClipboardWriting {
        var fails = false
        var written: [String] = []

        func write(_ text: String) throws {
            if fails { throw ClipboardWriteError() }
            written.append(text)
        }
    }

    private let writer = Writer()

    /// Entries are C, B, A from top to bottom.
    private func makeModel() -> HistoryViewModel {
        let model = HistoryViewModel(writer: writer)
        for text in ["A", "B", "C"] { model.record(text) }
        model.beginSession()
        return model
    }

    func testNewEntryKeepsSelectionOnSameEntry() {
        let model = makeModel()
        model.moveSelection(by: 1)
        model.record("X")
        XCTAssertEqual(model.selectedIndex, 2)
        model.confirmSelection()
        XCTAssertEqual(writer.written, ["B"])
    }

    func testSelectionMovesToNeighbourWhenEntryIsDropped() {
        let model = makeModel()
        model.moveSelection(by: 2)
        model.setLimit(2)
        XCTAssertEqual(model.selectedIndex, 1)
        model.clear()
        XCTAssertNil(model.selectedID)
        model.confirmSelection()
        XCTAssertEqual(writer.written, [])
    }

    func testSelectionStaysInsideList() {
        let model = makeModel()
        model.moveSelection(by: -1)
        XCTAssertEqual(model.selectedIndex, 0)
        model.moveSelection(by: 10)
        XCTAssertEqual(model.selectedIndex, 2)
    }

    func testEachSessionStartsAtNewestEntry() {
        let model = makeModel()
        let session = model.session
        model.moveSelection(by: 2)
        model.beginSession()
        XCTAssertEqual(model.selectedIndex, 0)
        XCTAssertNotEqual(model.session, session)
    }

    func testPreviewSkipsLongBlankStart() {
        for blank in ["\n", " ", " \n\t"] {
            XCTAssertEqual(EntryRow.preview(of: String(repeating: blank, count: 400) + "a\n b"), "a ⏎ b")
        }
    }

    func testFailedWriteKeepsPanelOpen() {
        let model = makeModel()
        var finished = 0
        model.onFinish = { finished += 1 }

        writer.fails = true
        model.confirmSelection()
        XCTAssertTrue(model.writeFailed)
        XCTAssertEqual(finished, 0)

        writer.fails = false
        model.confirmSelection()
        XCTAssertFalse(model.writeFailed)
        XCTAssertEqual(finished, 1)
    }
}
