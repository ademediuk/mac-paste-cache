import AppKit
import Core

/// Reads the pasteboard into a `ClipboardSnapshot`.
///
/// Type identifiers are read first. If they mark the change as concealed or as
/// files, the text is not read at all.
///
/// Newer macOS versions let the user forbid programmatic pasteboard reads. The API to
/// query that state is not in the macOS 13 SDK, so it is looked up at run time.
@MainActor
public enum PasteboardAccess {
    /// Raw values of `NSPasteboard.AccessBehavior`, which the SDK does not declare.
    private enum Behavior {
        static let alwaysAllow = 2
        static let alwaysDeny = 3
    }

    /// `nil` on systems that do not restrict pasteboard reads.
    private static func behavior(of pasteboard: NSPasteboard) -> Int? {
        let name = "accessBehavior"
        guard pasteboard.responds(to: NSSelectorFromString(name)) else { return nil }
        return pasteboard.value(forKey: name) as? Int
    }

    /// Whether the user has forbidden reads for this app. Does not cause a prompt.
    public static func isDenied(for pasteboard: NSPasteboard) -> Bool {
        behavior(of: pasteboard) == Behavior.alwaysDeny
    }

    /// The types only, without reading any content. `nil` as in `snapshot(of:at:)`.
    static func types(of pasteboard: NSPasteboard, at changeCount: Int) -> Set<String>? {
        guard pasteboard.changeCount == changeCount else { return nil }
        let types = Set((pasteboard.types ?? []).map(\.rawValue))
        return pasteboard.changeCount == changeCount ? types : nil
    }

    /// Returns `nil` if the pasteboard is not, or no longer, at `changeCount`. Types and
    /// text could then come from different copies, and a password could lose its marker.
    public static func snapshot(of pasteboard: NSPasteboard, at changeCount: Int) -> ClipboardSnapshot? {
        guard let types = types(of: pasteboard, at: changeCount) else { return nil }
        // Without a text type there is nothing to read, and trying could cause a prompt.
        guard CapturePolicy.skipReason(forTypes: types) == nil,
              types.contains(NSPasteboard.PasteboardType.string.rawValue)
        else { return ClipboardSnapshot(types: types, text: nil) }

        let text = pasteboard.string(forType: .string)
        guard pasteboard.changeCount == changeCount else { return nil }
        let isRestricted = behavior(of: pasteboard).map { $0 != Behavior.alwaysAllow } ?? false
        return ClipboardSnapshot(types: types, text: text, isAccessDenied: text == nil && isRestricted)
    }
}
