import CoreGraphics
import Foundation

/// Interface languages. Raw values are the names of the translation files.
public enum AppLanguage: String, CaseIterable, Sendable {
    case english = "en"
    case chineseSimplified = "zh-Hans"
    case chineseTraditional = "zh-Hant"
    case spanish = "es"
    case arabic = "ar"
    case french = "fr"
    case portuguese = "pt-BR"
    case russian = "ru"
    case german = "de"
    case japanese = "ja"
    case korean = "ko"
    case hindi = "hi"
    case turkish = "tr"
    case vietnamese = "vi"
    case indonesian = "id"
    case italian = "it"
    case ukrainian = "uk"
    case polish = "pl"
    case dutch = "nl"
    case thai = "th"

    /// The language's own name, so that anyone can find theirs in the list.
    public var nativeName: String {
        switch self {
        case .english: return "English"
        case .chineseSimplified: return "简体中文"
        case .chineseTraditional: return "繁體中文"
        case .spanish: return "Español"
        case .arabic: return "العربية"
        case .french: return "Français"
        case .portuguese: return "Português (Brasil)"
        case .russian: return "Русский"
        case .german: return "Deutsch"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .hindi: return "हिन्दी"
        case .turkish: return "Türkçe"
        case .vietnamese: return "Tiếng Việt"
        case .indonesian: return "Bahasa Indonesia"
        case .italian: return "Italiano"
        case .ukrainian: return "Українська"
        case .polish: return "Polski"
        case .dutch: return "Nederlands"
        case .thai: return "ไทย"
        }
    }

    public var isRightToLeft: Bool { self == .arabic }
}

public enum AppTheme: String, CaseIterable, Sendable {
    case system, light, dark
}

public enum AppFontSize: String, CaseIterable, Sendable {
    case small, medium, large
}

/// Where the history panel opens on the screen with the mouse pointer.
public enum PanelPlacement: String, CaseIterable, Sendable {
    case topLeft, top, topRight
    case left, center, right
    case bottomLeft, bottom, bottomRight
    case pointer
    /// Where the user dragged the panel, see `PanelPosition`.
    case custom
}

/// The panel's top left corner as a fraction of the screen, measured from the top left.
/// A fraction, so that the place also makes sense on a screen of another size.
public struct PanelPosition: Sendable, Equatable {
    public let x: Double
    public let y: Double

    /// Returns `nil` for values outside 0...1.
    public init?(x: Double, y: Double) {
        guard (0...1).contains(x), (0...1).contains(y) else { return nil }
        self.x = x
        self.y = y
    }
}

/// Size and position of the history panel. Coordinates have their origin at the bottom left, as in AppKit.
public enum PanelLayout {
    public static let edgeMargin: CGFloat = 12
    /// Rows of space for the "history is empty" message, and the smallest panel.
    private static let minimumRows = 3

    /// Height that shows up to `visibleItems` rows. A shorter history gives a shorter panel.
    public static func height(
        entryCount: Int,
        visibleItems: Int,
        rowHeight: CGFloat,
        spacing: CGFloat,
        padding: CGFloat
    ) -> CGFloat {
        let rows = CGFloat(max(min(entryCount, visibleItems), minimumRows))
        return rows * rowHeight + (rows - 1) * spacing + 2 * padding
    }

    /// The panel's frame, always inside `visibleFrame`.
    public static func frame(
        placement: PanelPlacement,
        size: CGSize,
        visibleFrame: CGRect,
        pointer: CGPoint,
        position: PanelPosition? = nil
    ) -> CGRect {
        if placement == .custom, let position {
            let corner = CGPoint(
                x: visibleFrame.minX + position.x * visibleFrame.width,
                y: visibleFrame.maxY - position.y * visibleFrame.height
            )
            let frame = CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height)
            return clamp(frame, to: visibleFrame)
        }

        let area = visibleFrame.insetBy(dx: edgeMargin, dy: edgeMargin)
        let width = min(size.width, area.width)
        let height = min(size.height, area.height)

        let x: CGFloat
        switch placement {
        case .topLeft, .left, .bottomLeft: x = area.minX
        case .top, .center, .bottom, .custom: x = area.midX - width / 2
        case .topRight, .right, .bottomRight: x = area.maxX - width
        case .pointer: x = min(max(pointer.x, area.minX), area.maxX - width)
        }

        let y: CGFloat
        switch placement {
        case .topLeft, .top, .topRight: y = area.maxY - height
        case .left, .center, .right, .custom: y = area.midY - height / 2
        case .bottomLeft, .bottom, .bottomRight: y = area.minY
        // The panel hangs below the pointer.
        case .pointer: y = min(max(pointer.y - height, area.minY), area.maxY - height)
        }
        return CGRect(x: x.rounded(), y: y.rounded(), width: width, height: height)
    }

    /// The position to save for a panel that was dragged to `frame`.
    public static func position(of frame: CGRect, in visibleFrame: CGRect) -> PanelPosition? {
        guard visibleFrame.width > 0, visibleFrame.height > 0 else { return nil }
        let frame = clamp(frame, to: visibleFrame)
        return PanelPosition(
            x: (frame.minX - visibleFrame.minX) / visibleFrame.width,
            y: (visibleFrame.maxY - frame.maxY) / visibleFrame.height
        )
    }

    /// Moves and, if necessary, shrinks `frame` so that it is inside `area`.
    private static func clamp(_ frame: CGRect, to area: CGRect) -> CGRect {
        let width = min(frame.width, area.width)
        let height = min(frame.height, area.height)
        let x = min(max(frame.minX.rounded(), area.minX), area.maxX - width)
        let top = min(max(frame.maxY.rounded(), area.minY + height), area.maxY)
        return CGRect(x: x, y: top - height, width: width, height: height)
    }
}

/// Size and position of the settings window.
public enum WindowLayout {
    /// Resizes `frame` to `size`, keeping its top left corner where possible. The
    /// result is always inside `visibleFrame`.
    public static func frame(resizing frame: CGRect, to size: CGSize, visibleFrame: CGRect) -> CGRect {
        let width = min(size.width, visibleFrame.width)
        let height = min(size.height, visibleFrame.height)
        let x = min(max(frame.minX, visibleFrame.minX), visibleFrame.maxX - width)
        let y = min(max(frame.maxY - height, visibleFrame.minY), visibleFrame.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
