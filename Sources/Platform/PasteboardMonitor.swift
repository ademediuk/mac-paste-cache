import AppKit
import Core

/// Polls `NSPasteboard.changeCount`. macOS has no clipboard change notification,
/// so polling is the only option; reading the counter is cheap and the timer has
/// a generous tolerance so the system can coalesce wakeups.
///
/// Apps clear the pasteboard first and then add text and markers, and only the
/// clearing changes the counter. So a change is read after a short delay, and
/// read again a few times while it has no text. Once there is text, it is read only
/// after one more delay, because the marker of a password may arrive after the text.
@MainActor
public final class PasteboardMonitor: NSObject, ClipboardMonitoring {
    private let pasteboard: NSPasteboard
    private let interval: TimeInterval
    private static let readDelay: TimeInterval = 0.05
    private static let maxReads = 5
    private var readsLeft = 0
    private var hasSeenText = false
    private var timer: Timer?
    private var lastChangeCount: Int
    private var onChange: (@MainActor (ClipboardSnapshot) -> Void)?

    public init(pasteboard: NSPasteboard, interval: TimeInterval = 0.5) {
        self.pasteboard = pasteboard
        self.interval = interval
        self.lastChangeCount = pasteboard.changeCount
        super.init()
    }

    public func start(onChange: @escaping @MainActor (ClipboardSnapshot) -> Void) {
        stop()
        self.onChange = onChange
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(
            timeInterval: interval,
            target: self,
            selector: #selector(poll),
            userInfo: nil,
            repeats: true
        )
        timer.tolerance = interval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        onChange = nil
        cancelRead()
    }

    @objc private func poll() {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount
        cancelRead()
        readsLeft = Self.maxReads
        hasSeenText = false
        scheduleRead()
    }

    @objc private func read() {
        // If the pasteboard has changed again, the next poll starts over.
        guard let types = PasteboardAccess.types(of: pasteboard, at: lastChangeCount) else { return }
        readsLeft -= 1
        let mayRead = CapturePolicy.skipReason(forTypes: types) == nil
        if mayRead, !hasSeenText, types.contains(NSPasteboard.PasteboardType.string.rawValue) {
            hasSeenText = true
            scheduleRead()
            return
        }
        guard let snapshot = PasteboardAccess.snapshot(of: pasteboard, at: lastChangeCount) else { return }
        // A refused read is not repeated: each attempt could show another prompt.
        let isIncomplete = mayRead && snapshot.text == nil && !snapshot.isAccessDenied
        if isIncomplete, readsLeft > 0 {
            scheduleRead()
        } else {
            onChange?(snapshot)
        }
    }

    private func scheduleRead() {
        perform(#selector(read), with: nil, afterDelay: Self.readDelay, inModes: [.common])
    }

    private func cancelRead() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(read), object: nil)
    }
}
