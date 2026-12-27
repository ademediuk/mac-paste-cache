import AppKit
import Core
import Localization
import Platform

/// Everything the app needs from macOS. Tests replace it, so that they never touch the
/// user's clipboard, settings or active window.
@MainActor
struct SystemServices {
    var defaults: UserDefaults
    var monitor: ClipboardMonitoring
    var writer: ClipboardWriting
    var makeHotkey: (@escaping @MainActor @Sendable () -> Void) -> HotkeyRegistering
    var loginItem: LoginItemControlling
    var pasteCommand: PasteCommanding
    var isClipboardDenied: @MainActor () -> Bool
    var isAppActive: @MainActor () -> Bool
    var activateApp: @MainActor () -> Void
    var askToQuit: @MainActor (Localizer) -> QuitAnswer
    var terminate: @MainActor () -> Void

    static func live() -> SystemServices {
        let pasteboard = NSPasteboard.general
        return SystemServices(
            defaults: .standard,
            monitor: PasteboardMonitor(pasteboard: pasteboard),
            writer: PasteboardWriter(pasteboard: pasteboard),
            makeHotkey: { GlobalHotkey(action: $0) },
            loginItem: LoginItem(),
            pasteCommand: PasteCommand(),
            isClipboardDenied: { PasteboardAccess.isDenied(for: pasteboard) },
            isAppActive: { NSApp.isActive },
            activateApp: { NSApp.activate(ignoringOtherApps: true) },
            askToQuit: { QuitDialog.ask($0) },
            terminate: { NSApp.terminate(nil) }
        )
    }
}
