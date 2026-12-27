import Foundation

@MainActor
public protocol ClipboardMonitoring: AnyObject {
    func start(onChange: @escaping @MainActor (ClipboardSnapshot) -> Void)
    func stop()
}

@MainActor
public protocol ClipboardWriting: AnyObject {
    /// Throws `ClipboardWriteError` if the clipboard did not accept the text.
    func write(_ text: String) throws
}

public struct ClipboardWriteError: Error, Equatable {
    public init() {}
}
