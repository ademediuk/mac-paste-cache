import AppKit
import Core
import Platform
import XCTest

/// Uses private pasteboards, never the user's clipboard.
@MainActor
final class PasteboardTests: XCTestCase {
    private static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    private func withPasteboard(_ body: (NSPasteboard) throws -> Void) rethrows {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        try body(pasteboard)
    }

    /// Runs `change` while the pasteboard is watched and returns what was reported.
    private func snapshots(
        of pasteboard: NSPasteboard,
        for duration: TimeInterval = 0.6,
        during change: () -> Void
    ) -> [ClipboardSnapshot] {
        var result: [ClipboardSnapshot] = []
        let monitor = PasteboardMonitor(pasteboard: pasteboard, interval: 0.02)
        monitor.start { result.append($0) }
        change()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: duration))
        monitor.stop()
        return result
    }

    func testConcealedAndFileTextIsNotRead() throws {
        for type in [Self.concealed, .fileURL] {
            try withPasteboard { pasteboard in
                pasteboard.clearContents()
                pasteboard.setString("file:///tmp/a", forType: type)
                pasteboard.setString("secret", forType: .string)
                let snapshot = try XCTUnwrap(
                    PasteboardAccess.snapshot(of: pasteboard, at: pasteboard.changeCount)
                )
                XCTAssertTrue(snapshot.types.contains(type.rawValue))
                XCTAssertNil(snapshot.text)
            }
        }
    }

    func testOutdatedChangeGivesNoSnapshot() {
        withPasteboard { pasteboard in
            let changeCount = pasteboard.clearContents()
            pasteboard.clearContents()
            XCTAssertNil(PasteboardAccess.snapshot(of: pasteboard, at: changeCount))
        }
    }

    func testWriterPutsTextOnPasteboard() throws {
        try withPasteboard { pasteboard in
            try PasteboardWriter(pasteboard: pasteboard).write("text")
            XCTAssertEqual(pasteboard.string(forType: .string), "text")
        }
    }

    func testCopyIsReportedOnce() {
        withPasteboard { pasteboard in
            let result = snapshots(of: pasteboard) {
                pasteboard.clearContents()
                pasteboard.setString("text", forType: .string)
            }
            XCTAssertEqual(result.map(\.text), ["text"])
        }
    }

    func testTextAddedAfterClearingIsNotLost() {
        withPasteboard { pasteboard in
            let result = snapshots(of: pasteboard) {
                pasteboard.clearContents()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.12))
                pasteboard.setString("late", forType: .string)
            }
            XCTAssertEqual(result.map(\.text), ["late"])
        }
    }

    func testTextIsNotReadIfMarkerArrivesLater() {
        withPasteboard { pasteboard in
            let result = snapshots(of: pasteboard) {
                pasteboard.clearContents()
                pasteboard.setString("secret", forType: .string)
                // The first look at the pasteboard happens before the marker is there.
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.09))
                pasteboard.setString("", forType: Self.concealed)
            }
            XCTAssertEqual(result.count, 1)
            XCTAssertNil(result.first?.text)
        }
    }

    func testChangeWithoutTextIsReportedOnce() {
        withPasteboard { pasteboard in
            let result = snapshots(of: pasteboard) { pasteboard.clearContents() }
            XCTAssertEqual(result.count, 1)
            XCTAssertNil(result.first?.text)
        }
    }

    func testStoppedMonitorReportsNothing() {
        withPasteboard { pasteboard in
            var count = 0
            let monitor = PasteboardMonitor(pasteboard: pasteboard, interval: 0.02)
            monitor.start { _ in count += 1 }
            pasteboard.clearContents()
            pasteboard.setString("text", forType: .string)
            // Long enough to notice the change, too short to read it.
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.04))
            monitor.stop()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            XCTAssertEqual(count, 0)
        }
    }
}
