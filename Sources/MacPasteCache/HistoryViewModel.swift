import Core
import Foundation

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var entries: [ClipEntry] = []
    /// An id and not a position, because new entries shift the positions.
    @Published private(set) var selectedID: ClipEntry.ID?
    @Published private(set) var writeFailed = false
    /// Number of times the panel was opened.
    @Published private(set) var session = 0

    /// Called after an entry was put on the clipboard; the panel closes itself.
    var onFinish: (() -> Void)?

    private var history: ClipHistory
    private let writer: ClipboardWriting
    private let now: () -> Date

    init(
        history: ClipHistory = ClipHistory(),
        writer: ClipboardWriting,
        now: @escaping () -> Date = Date.init
    ) {
        self.history = history
        self.writer = writer
        self.now = now
        self.entries = history.entries
        self.selectedID = history.entries.first?.id
    }

    func record(_ text: String) {
        history.record(text, at: now())
        refresh()
    }

    func setLimit(_ limit: Int) {
        guard limit != history.limit else { return }
        history.setLimit(limit)
        refresh()
    }

    var canClear: Bool {
        entries.contains { !$0.isProtected }
    }

    func clear() {
        history.clear()
        refresh()
    }

    // MARK: - Panel

    var selectedIndex: Int? {
        entries.firstIndex { $0.id == selectedID }
    }

    /// Called each time the panel opens: it starts at the newest entry.
    func beginSession() {
        selectedID = entries.first?.id
        writeFailed = false
        session += 1
    }

    func moveSelection(by delta: Int) {
        guard let selectedIndex else { return }
        selectedID = entries[min(max(selectedIndex + delta, 0), entries.count - 1)].id
    }

    func confirmSelection() {
        guard let selectedIndex else { return }
        choose(entries[selectedIndex])
    }

    func choose(_ entry: ClipEntry) {
        do {
            try writer.write(entry.content)
            writeFailed = false
            onFinish?()
        } catch {
            // The writer has logged it. The panel stays open and shows a message.
            writeFailed = true
        }
    }

    /// Takes over the changed history. The selection stays on the same entry; if that
    /// entry is gone, it moves to the one now in its place.
    private func refresh() {
        let oldIndex = selectedIndex ?? 0
        entries = history.entries
        if selectedIndex == nil {
            selectedID = entries.isEmpty ? nil : entries[min(oldIndex, entries.count - 1)].id
        }
    }
}
