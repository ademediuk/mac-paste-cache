import Foundation

public struct HotkeyModifiers: OptionSet, Sendable, Hashable, Codable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let control = HotkeyModifiers(rawValue: 1 << 0)
    public static let option = HotkeyModifiers(rawValue: 1 << 1)
    public static let shift = HotkeyModifiers(rawValue: 1 << 2)
    public static let command = HotkeyModifiers(rawValue: 1 << 3)

    /// Symbols in the order macOS menus use.
    public var symbols: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option) { result += "⌥" }
        if contains(.shift) { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }

    var count: Int { rawValue.nonzeroBitCount }
}

/// A shortcut. The key code is a physical key, so it works in any keyboard layout.
public struct Hotkey: Sendable, Equatable, Codable {
    public let keyCode: UInt32
    public let modifiers: HotkeyModifiers

    public init(keyCode: UInt32, modifiers: HotkeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// ⌃⌥V: 9 is the virtual key code of V.
    public static let `default` = Hotkey(keyCode: 9, modifiers: [.control, .option])

    /// Two modifiers, one of them ⌃ or ⌘. This keeps the app from taking over
    /// everyday shortcuts such as ⌘V, and from blocking typing with ⌥ and ⇧.
    public var isAllowed: Bool {
        modifiers.count >= 2 && !modifiers.isDisjoint(with: [.control, .command])
    }
}
