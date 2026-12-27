import AppKit
import Core
import OSLog

@MainActor
public final class PasteboardWriter: ClipboardWriting {
    private let pasteboard: NSPasteboard
    private let logger = Logger(subsystem: "dev.macpastecache.app", category: "PasteboardWriter")

    public init(pasteboard: NSPasteboard) {
        self.pasteboard = pasteboard
    }

    public func write(_ text: String) throws {
        pasteboard.clearContents()
        if !pasteboard.setString(text, forType: .string) {
            logger.error("Failed to write text to the pasteboard")
            throw ClipboardWriteError()
        }
    }
}
