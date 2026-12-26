import Foundation

/// Clipboard history, newest first.
///
/// It lives in memory only and starts empty on every launch. This is a privacy
/// requirement: never write entries to disk, `UserDefaults` or logs.
public struct ClipHistory: Sendable, Equatable {
    public static let defaultMaxTotalBytes = 64 * 1_048_576

    public private(set) var entries: [ClipEntry]
    /// Greatest number of unprotected entries; the oldest ones are dropped first.
    public private(set) var limit: Int
    /// Greatest size of all unprotected entries together, since a thousand large ones
    /// would take a gigabyte. The newest entry is kept even if it is larger.
    public let maxTotalBytes: Int

    public init(
        entries: [ClipEntry] = [],
        limit: Int = 1000,
        maxTotalBytes: Int = ClipHistory.defaultMaxTotalBytes
    ) {
        self.maxTotalBytes = maxTotalBytes
        self.entries = entries.sorted { $0.copiedAt > $1.copiedAt }
        self.limit = limit
        trim()
    }

    public mutating func setLimit(_ limit: Int) {
        self.limit = limit
        trim()
    }

    /// Removes everything except pinned entries and open tasks.
    public mutating func clear() {
        entries.removeAll { !$0.isProtected }
    }

    /// Adds copied text. A repeated copy moves the existing entry to the top
    /// and keeps its id, pin and task state.
    @discardableResult
    public mutating func record(_ content: String, at date: Date) -> ClipEntry {
        let hash = ClipEntry.hash(of: content)
        if let index = entries.firstIndex(where: { $0.contentHash == hash }) {
            var existing = entries.remove(at: index)
            existing.copiedAt = date
            entries.insert(existing, at: 0)
            return existing
        }
        let entry = ClipEntry(content: content, copiedAt: date)
        entries.insert(entry, at: 0)
        trim()
        return entry
    }

    public func entry(id: ClipEntry.ID) -> ClipEntry? {
        entries.first { $0.id == id }
    }

    public mutating func setPinned(_ isPinned: Bool, id: ClipEntry.ID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned = isPinned
        trim()
    }

    public mutating func setTaskState(_ state: TaskState, id: ClipEntry.ID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].taskState = state
        trim()
    }

    private mutating func trim() {
        var kept = 0
        var bytes = 0
        entries.removeAll { entry in
            if entry.isProtected { return false }
            kept += 1
            bytes += entry.byteCount
            return kept > limit || (kept > 1 && bytes > maxTotalBytes)
        }
    }
}
