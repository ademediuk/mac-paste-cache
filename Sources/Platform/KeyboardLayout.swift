import Carbon.HIToolbox
import Foundation

/// The Latin keyboard layout, which macOS uses for shortcuts even while a Cyrillic one is active.
enum KeyboardLayout {
    /// The key that gives `character` together with ⌘. It differs between layouts, e.g. in Dvorak.
    static func keyCode(forCommand character: String) -> UInt32? {
        (0..<128).first { self.character(for: $0, carbonModifiers: cmdKey) == character }
    }

    /// The uppercase character of a key.
    static func character(for keyCode: UInt32, carbonModifiers: Int = 0) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { buffer -> OSStatus in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return OSStatus(paramErr)
            }
            return UCKeyTranslate(
                layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay),
                UInt32((carbonModifiers >> 8) & 0xFF), UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        let text = String(utf16CodeUnits: characters, count: length)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return text.isEmpty ? nil : text.uppercased()
    }
}
