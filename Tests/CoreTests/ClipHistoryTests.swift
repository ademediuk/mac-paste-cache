import Core
import XCTest

final class ClipHistoryTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testStartsEmpty() {
        XCTAssertTrue(ClipHistory().entries.isEmpty)
    }

    func testNewEntriesGoOnTop() {
        var history = ClipHistory()
        history.record("first", at: t0)
        history.record("second", at: t0.addingTimeInterval(1))

        XCTAssertEqual(history.entries.map(\.content), ["second", "first"])
    }

    func testRepeatedCopyMovesEntryUpAndKeepsIdentity() {
        var history = ClipHistory()
        let original = history.record("text", at: t0)
        history.record("other", at: t0.addingTimeInterval(1))
        history.setPinned(true, id: original.id)
        history.setTaskState(.open, id: original.id)

        let later = t0.addingTimeInterval(2)
        let repeated = history.record("text", at: later)

        XCTAssertEqual(history.entries.count, 2)
        XCTAssertEqual(history.entries.first?.id, original.id)
        XCTAssertEqual(repeated.id, original.id)
        XCTAssertEqual(repeated.copiedAt, later)
        XCTAssertTrue(repeated.isPinned)
        XCTAssertEqual(repeated.taskState, .open)
    }

    func testContentDifferingOnlyInCaseIsNotADuplicate() {
        var history = ClipHistory()
        history.record("Text", at: t0)
        history.record("text", at: t0.addingTimeInterval(1))

        XCTAssertEqual(history.entries.count, 2)
    }

    func testInitSortsNewestFirst() {
        let old = ClipEntry(content: "old", copiedAt: t0)
        let new = ClipEntry(content: "new", copiedAt: t0.addingTimeInterval(5))

        let history = ClipHistory(entries: [old, new])

        XCTAssertEqual(history.entries.map(\.content), ["new", "old"])
    }

    func testHashIsSHA256Hex() {
        XCTAssertEqual(
            ClipEntry.hash(of: "abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
    }

    func testLimitDropsOldestUnprotectedEntries() {
        var history = ClipHistory(limit: 2)
        let pinned = history.record("pinned", at: t0)
        history.setPinned(true, id: pinned.id)
        let task = history.record("task", at: t0.addingTimeInterval(1))
        history.setTaskState(.open, id: task.id)
        for (offset, text) in ["a", "b", "c"].enumerated() {
            history.record(text, at: t0.addingTimeInterval(Double(offset + 2)))
        }

        XCTAssertEqual(history.entries.map(\.content), ["c", "b", "task", "pinned"])
    }

    func testLoweringLimitTrimsAtOnce() {
        var history = ClipHistory()
        for offset in 0..<5 {
            history.record("\(offset)", at: t0.addingTimeInterval(Double(offset)))
        }
        history.setLimit(2)

        XCTAssertEqual(history.entries.map(\.content), ["4", "3"])
    }

    func testTotalSizeDropsOldestEntries() {
        var history = ClipHistory(maxTotalBytes: 6)
        // "éé" is 4 bytes in UTF-8.
        for (offset, text) in ["aa", "éé", "bb"].enumerated() {
            history.record(text, at: t0.addingTimeInterval(Double(offset)))
        }
        XCTAssertEqual(history.entries.map(\.content), ["bb", "éé"])

        history.record("larger than the limit", at: t0.addingTimeInterval(3))
        XCTAssertEqual(history.entries.map(\.content), ["larger than the limit"])
    }

    func testClearKeepsPinnedAndOpenTasksOnly() {
        var history = ClipHistory()
        let pinned = history.record("pinned", at: t0)
        let open = history.record("open", at: t0.addingTimeInterval(1))
        let done = history.record("done", at: t0.addingTimeInterval(2))
        history.record("plain", at: t0.addingTimeInterval(3))
        history.setPinned(true, id: pinned.id)
        history.setTaskState(.open, id: open.id)
        history.setTaskState(.done, id: done.id)

        history.clear()

        XCTAssertEqual(history.entries.map(\.content), ["open", "pinned"])
    }
}
