import Carbon.HIToolbox
@testable import Platform
import XCTest

/// Only looks at the events. Sending them would paste into the user's window.
final class PasteCommandTests: XCTestCase {
    func testEventsPressAndReleaseCommandV() throws {
        let events = PasteCommand.events()
        XCTAssertEqual(events.map(\.type), [.keyDown, .keyUp])
        for event in events {
            XCTAssertEqual(event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift]), .maskCommand)
            let code = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
            XCTAssertEqual(KeyboardLayout.character(for: code, carbonModifiers: cmdKey), "V")
        }
    }
}
