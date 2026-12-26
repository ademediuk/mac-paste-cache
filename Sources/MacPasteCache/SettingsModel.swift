import Core
import Localization
import OSLog
import Platform
import SwiftUI

/// Kept as a value, not as text, so that the message follows a language change.
enum HotkeyProblem: Equatable {
    case notAllowed
    case inUse(Hotkey)
    case failed(Hotkey)
}

/// State of the settings window. Saves each change and passes it on to the running app.
@MainActor
final class SettingsModel: ObservableObject {
    @Published private(set) var settings: AppSettings
    @Published private(set) var localizer: Localizer
    @Published private(set) var hotkeyProblem: HotkeyProblem?
    @Published private(set) var isRecordingHotkey = false
    /// macOS does not let the app read the clipboard, so nothing can be saved.
    @Published private(set) var isClipboardAccessDenied = false
    /// Without permission the user has to press ⌘V after choosing an entry.
    @Published private(set) var isPasteAllowed: Bool
    @Published private(set) var loginItemStatus: LoginItem.Status
    /// The system's description of the last failure.
    @Published private(set) var loginItemError: String?

    /// Called after settings other than the hotkey have changed.
    var onChange: ((AppSettings) -> Void)?

    private let logger = Logger(subsystem: "dev.macpastecache.app", category: "Settings")
    private let store: SettingsStore
    private let globalHotkey: GlobalHotkey
    private let loginItem: LoginItem
    private let pasteCommand: PasteCommand

    init(store: SettingsStore, globalHotkey: GlobalHotkey, loginItem: LoginItem, pasteCommand: PasteCommand) {
        self.store = store
        self.globalHotkey = globalHotkey
        self.loginItem = loginItem
        self.pasteCommand = pasteCommand
        let settings = store.load()
        self.settings = settings
        localizer = Localizer(language: settings.language)
        loginItemStatus = loginItem.status
        isPasteAllowed = pasteCommand.isAllowed
    }

    func update<Value: Equatable>(_ keyPath: WritableKeyPath<AppSettings, Value>, to value: Value) {
        guard settings[keyPath: keyPath] != value else { return }
        settings[keyPath: keyPath] = value
        store.save(settings)
        if localizer.language != (settings.language ?? Localizer.systemLanguage()) {
            localizer = Localizer(language: settings.language)
        }
        onChange?(settings)
    }

    func binding<Value: Equatable>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: { self.update(keyPath, to: $0) }
        )
    }

    /// Remembers where the user dragged the history panel.
    func savePanelPosition(_ position: PanelPosition) {
        update(\.panelPosition, to: position)
        update(\.panelPlacement, to: .custom)
    }

    func setClipboardAccessDenied(_ isDenied: Bool) {
        if isClipboardAccessDenied != isDenied { isClipboardAccessDenied = isDenied }
    }

    // MARK: - Pasting

    /// Pastes the clipboard into the user's window, or asks for the permission to do so.
    func paste() {
        refreshPasteAccess()
        if isPasteAllowed { pasteCommand.send() } else { pasteCommand.requestAccess() }
    }

    func refreshPasteAccess() {
        let isAllowed = pasteCommand.isAllowed
        if isPasteAllowed != isAllowed { isPasteAllowed = isAllowed }
    }

    func openPasteSettings() {
        // Also adds the app to the list there.
        pasteCommand.requestAccess()
        pasteCommand.openSystemSettings()
    }

    // MARK: - Hotkey

    var hotkeyName: String { name(of: settings.hotkey) }

    func message(for problem: HotkeyProblem) -> String {
        switch problem {
        case .notAllowed: return localizer(.hotkeyNotAllowed)
        case .inUse(let hotkey): return localizer(.hotkeyInUse, name(of: hotkey))
        case .failed(let hotkey): return localizer(.hotkeyFailed, name(of: hotkey))
        }
    }

    private func name(of hotkey: Hotkey) -> String {
        let name = HotkeyFormatter.string(for: hotkey, spaceName: localizer(.keySpace))
        // Isolated, so that right-to-left text does not reverse the order of the keys.
        return localizer.language.isRightToLeft ? "\u{2066}\(name)\u{2069}" : name
    }

    /// Registers the saved shortcut. Returns false if it could not be registered.
    @discardableResult
    func activateHotkey() -> Bool {
        do {
            try globalHotkey.register(settings.hotkey)
            hotkeyProblem = nil
            return true
        } catch {
            report(error, for: settings.hotkey)
            return false
        }
    }

    /// Frees the shortcut, so that pressing it can be recorded.
    func startRecordingHotkey() {
        hotkeyProblem = nil
        globalHotkey.unregister()
        isRecordingHotkey = true
    }

    func cancelRecordingHotkey() {
        guard isRecordingHotkey else { return }
        isRecordingHotkey = false
        activateHotkey()
    }

    /// Switches to a new shortcut and ends recording. If it cannot be used, the previous one stays.
    func changeHotkey(to hotkey: Hotkey) {
        isRecordingHotkey = false
        guard hotkey.isAllowed else {
            activateHotkey()
            hotkeyProblem = .notAllowed
            return
        }
        do {
            try globalHotkey.register(hotkey)
            settings.hotkey = hotkey
            store.save(settings)
            hotkeyProblem = nil
        } catch {
            if activateHotkey() {
                report(error, for: hotkey)
            }
        }
    }

    private func report(_ error: Error, for hotkey: Hotkey) {
        logger.error("Hotkey registration failed: \(String(describing: error), privacy: .public)")
        hotkeyProblem = error as? HotkeyError == .alreadyInUse ? .inUse(hotkey) : .failed(hotkey)
    }

    // MARK: - Launch at login

    func refreshLoginItem() {
        loginItemStatus = loginItem.status
    }

    func setLaunchAtLogin(_ isEnabled: Bool) {
        do {
            try loginItem.setEnabled(isEnabled)
            loginItemError = nil
        } catch {
            logger.error("Login item change failed: \(error.localizedDescription, privacy: .public)")
            loginItemError = error.localizedDescription
        }
        refreshLoginItem()
    }

    func openLoginItemsSettings() {
        loginItem.openSystemSettings()
    }
}
