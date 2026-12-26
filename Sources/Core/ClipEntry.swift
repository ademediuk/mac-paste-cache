import CryptoKit
import Foundation

public enum TaskState: String, Sendable, Codable, CaseIterable {
    case none
    case open
    case done
}

/// One text item from the clipboard history.
public struct ClipEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let content: String
    /// SHA-256 of the UTF-8 content, lowercase hex. Identifies duplicates.
    public let contentHash: String
    /// Size of the UTF-8 content.
    public let byteCount: Int
    /// Time of the latest copy of this content.
    public var copiedAt: Date
    public var isPinned: Bool
    public var taskState: TaskState

    public init(
        id: UUID = UUID(),
        content: String,
        copiedAt: Date,
        isPinned: Bool = false,
        taskState: TaskState = .none
    ) {
        self.id = id
        self.content = content
        self.contentHash = ClipEntry.hash(of: content)
        self.byteCount = content.utf8.count
        self.copiedAt = copiedAt
        self.isPinned = isPinned
        self.taskState = taskState
    }

    /// Pinned entries and open tasks are never removed automatically or by clearing.
    public var isProtected: Bool {
        isPinned || taskState == .open
    }

    public static func hash(of content: String) -> String {
        SHA256.hash(data: Data(content.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
