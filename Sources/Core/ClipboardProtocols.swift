import Foundation

/// Watches the system clipboard and reports each change.
@MainActor
public protocol ClipboardMonitoring: AnyObject {
    func start(onChange: @escaping @MainActor (ClipboardSnapshot) -> Void)
    func stop()
}

/// Puts text on the system clipboard.
@MainActor
public protocol ClipboardWriting: AnyObject {
    /// Throws `ClipboardWriteError` if the clipboard did not accept the text.
    func write(_ text: String) throws
}

public struct ClipboardWriteError: Error, Equatable {
    public init() {}
}
