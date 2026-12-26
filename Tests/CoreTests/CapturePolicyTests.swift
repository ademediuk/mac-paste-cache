import Core
import XCTest

final class CapturePolicyTests: XCTestCase {
    private let plainText: Set<String> = ["public.utf8-plain-text"]

    func testPlainTextIsCaptured() {
        let decision = CapturePolicy().decide(ClipboardSnapshot(types: plainText, text: "hello"))
        XCTAssertEqual(decision, .capture("hello"))
    }

    func testConcealedTypeIsSkippedEvenWithText() {
        let snapshot = ClipboardSnapshot(
            types: plainText.union(["org.nspasteboard.ConcealedType"]),
            text: "secret"
        )
        XCTAssertEqual(CapturePolicy().decide(snapshot), .skip(.concealed))
    }

    func testTransientTypeIsSkipped() {
        let snapshot = ClipboardSnapshot(
            types: plainText.union(["org.nspasteboard.TransientType"]),
            text: "temp"
        )
        XCTAssertEqual(CapturePolicy().decide(snapshot), .skip(.concealed))
    }

    func testCopiedFilesAreSkipped() {
        let snapshot = ClipboardSnapshot(types: ["public.file-url", "public.utf8-plain-text"], text: "a.pdf")
        XCTAssertEqual(CapturePolicy().decide(snapshot), .skip(.file))
    }

    func testMissingTextIsSkipped() {
        let snapshot = ClipboardSnapshot(types: ["public.png"], text: nil)
        XCTAssertEqual(CapturePolicy().decide(snapshot), .skip(.noText))
    }

    func testRefusedAccessIsNotMissingText() {
        let snapshot = ClipboardSnapshot(types: plainText, text: nil, isAccessDenied: true)
        XCTAssertEqual(CapturePolicy().decide(snapshot), .skip(.accessDenied))
    }

    func testEmptyAndWhitespaceTextIsSkipped() {
        let policy = CapturePolicy()
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: "")), .skip(.empty))
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: " \n\t ")), .skip(.empty))
    }

    func testSizeLimitCountsUTF8Bytes() {
        let policy = CapturePolicy(maxBytes: 4)
        // "éé" is 4 bytes in UTF-8, "ééé" is 6.
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: "éé")), .capture("éé"))
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: "ééé")), .skip(.tooLarge))
    }

    func testDefaultLimitIsOneMegabyte() {
        let policy = CapturePolicy()
        let atLimit = String(repeating: "a", count: 1_048_576)
        let overLimit = atLimit + "a"
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: atLimit)), .capture(atLimit))
        XCTAssertEqual(policy.decide(ClipboardSnapshot(types: plainText, text: overLimit)), .skip(.tooLarge))
    }
}
