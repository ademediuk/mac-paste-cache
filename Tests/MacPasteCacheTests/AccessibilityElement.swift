import AppKit

/// Reads and operates the interface the way VoiceOver does. SwiftUI builds these elements
/// only on request, and they answer to the selectors without conforming to the protocol.
@MainActor
struct AccessibilityElement {
    let object: NSObject

    static func enable() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let selector = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        NSApp.perform(selector, with: NSNumber(value: true), with: "AXEnhancedUserInterface")
    }

    private func value(_ name: String) -> Any? {
        let selector = NSSelectorFromString(name)
        guard object.responds(to: selector) else { return nil }
        return object.perform(selector)?.takeUnretainedValue()
    }

    var role: String { value("accessibilityRole") as? String ?? "" }
    var help: String? { value("accessibilityHelp") as? String }
    var text: String? {
        if let label = value("accessibilityLabel") as? String, !label.isEmpty { return label }
        return value("accessibilityValue") as? String
    }
    var isOn: Bool { (value("accessibilityValue") as? NSNumber)?.boolValue ?? false }
    var children: [AccessibilityElement] {
        (value("accessibilityChildren") as? [NSObject] ?? []).map(AccessibilityElement.init)
    }
    /// The element and everything in it, in reading order.
    var all: [AccessibilityElement] { [self] + children.flatMap(\.all) }

    func press() {
        if let control = object as? NSControl ?? (object as? NSCell)?.controlView as? NSControl {
            control.performClick(nil)
        } else {
            _ = object.perform(NSSelectorFromString("accessibilityPerformPress"))
        }
    }
}
