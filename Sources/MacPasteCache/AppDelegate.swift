import AppKit
import Core
import Localization
import OSLog
import Platform
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "dev.macpastecache.app", category: "App")

    private let system: SystemServices
    private var hotkey: HotkeyRegistering?
    private var quitCommand: QuitCommand?
    private var isMonitoring = false
    private(set) var viewModel: HistoryViewModel?
    private(set) var panel: HistoryPanel?
    private(set) var settingsModel: SettingsModel?
    private(set) var settingsWindow: NSWindow?
    private(set) var statusItem: NSStatusItem?

    init(system: SystemServices) {
        self.system = system
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let viewModel = HistoryViewModel(writer: system.writer)
        let hotkey = system.makeHotkey { [weak self] in
            // Behind the quit dialog the panel would not react to clicks or keys.
            guard NSApp.modalWindow == nil else { return }
            self?.panel?.toggle()
        }
        let settingsModel = SettingsModel(
            store: SettingsStore(defaults: system.defaults),
            globalHotkey: hotkey,
            loginItem: system.loginItem,
            pasteCommand: system.pasteCommand
        )
        settingsModel.onChange = { [weak self] settings in
            self?.apply(settings)
        }
        let panel = HistoryPanel(model: viewModel, settings: settingsModel)
        viewModel.onFinish = { [weak panel, weak settingsModel, system] in
            panel?.dismiss()
            // While the app is active, its own settings window would get the ⌘V.
            if !system.isAppActive() { settingsModel?.paste() }
        }

        self.viewModel = viewModel
        self.panel = panel
        self.hotkey = hotkey
        self.settingsModel = settingsModel
        self.quitCommand = QuitCommand(
            settings: settingsModel,
            ask: system.askToQuit,
            terminate: system.terminate
        )

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        apply(settingsModel.settings)
        warnIfClipboardIsBlocked()

        let isHotkeyActive = settingsModel.activateHotkey()
        // The window also explains why the hotkey does not work.
        if settingsModel.settings.showsWindowAtLaunch || !isHotkeyActive {
            showSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        warnIfClipboardIsBlocked()
    }

    func applicationWillTerminate(_ notification: Notification) {
        system.monitor.stop()
        hotkey?.unregister()
    }

    private func apply(_ settings: AppSettings) {
        viewModel?.setLimit(settings.historyLimit)
        setMonitoring(!settings.isCapturePaused)
        switch settings.theme {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
        updateMenus(isPaused: settings.isCapturePaused)
    }

    /// While paused the pasteboard is not read at all. Starting again skips
    /// whatever was copied during the pause.
    private func setMonitoring(_ shouldMonitor: Bool) {
        guard shouldMonitor != isMonitoring else { return }
        isMonitoring = shouldMonitor
        if shouldMonitor {
            system.monitor.start { [weak self] snapshot in self?.handle(snapshot) }
        } else {
            system.monitor.stop()
        }
    }

    /// Only turns the warning on. A successful read is the proof that it can go.
    private func warnIfClipboardIsBlocked() {
        if system.isClipboardDenied() {
            settingsModel?.setClipboardAccessDenied(true)
        }
    }

    private func handle(_ snapshot: ClipboardSnapshot) {
        guard let settings = settingsModel?.settings else { return }
        if snapshot.isAccessDenied || snapshot.text != nil {
            settingsModel?.setClipboardAccessDenied(snapshot.isAccessDenied)
        }
        switch CapturePolicy(maxBytes: settings.maxEntryBytes).decide(snapshot) {
        case .capture(let text):
            viewModel?.record(text)
        case .skip(let reason):
            // The reason only, never the content.
            logger.debug("Skipped clipboard change: \(String(describing: reason), privacy: .public)")
        }
    }

    // MARK: - Menus

    private func updateMenus(isPaused: Bool) {
        guard let text = settingsModel?.localizer else { return }
        let direction: NSUserInterfaceLayoutDirection = text.language.isRightToLeft ? .rightToLeft : .leftToRight

        let menu = NSMenu()
        menu.userInterfaceLayoutDirection = direction
        menu.addItem(menuItem(text(.openHistory), #selector(showHistory)))
        menu.addItem(menuItem(text(isPaused ? .resume : .pause), #selector(togglePause)))
        menu.addItem(.separator())
        menu.addItem(menuItem(text(.settings), #selector(showSettings), key: ","))
        menu.addItem(menuItem(text(.quit), #selector(quit), key: "q"))
        statusItem?.menu = menu
        statusItem?.button?.image = isPaused ? Self.symbol("pause.circle") : Self.menuBarIcon
        statusItem?.button?.toolTip = "Mac Paste Cache\n" + text(isPaused ? .captureOff : .captureOn)

        // Never visible for a menu bar app, but gives the window ⌘W, ⌘, and ⌘Q.
        let windowMenu = NSMenu()
        windowMenu.addItem(menuItem(text(.settings), #selector(showSettings), key: ","))
        windowMenu.addItem(NSMenuItem(
            title: text(.closeWindow),
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        ))
        windowMenu.addItem(menuItem(text(.quit), #selector(quit), key: "q"))
        // Copies selected help text.
        windowMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        let root = NSMenuItem()
        root.submenu = windowMenu
        let mainMenu = NSMenu()
        mainMenu.addItem(root)
        NSApp.mainMenu = mainMenu
    }

    /// The packaged app has its own icon in Contents/Resources, `swift run` does not.
    private static let menuBarIcon: NSImage? = {
        guard let icon = NSImage(named: "MenuBarIcon") else { return symbol("doc.on.clipboard") }
        icon.isTemplate = true
        icon.accessibilityDescription = "Mac Paste Cache"
        return icon
    }()

    private static func symbol(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: "Mac Paste Cache")
    }

    private func menuItem(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    // MARK: - Actions

    @objc private func showHistory() {
        guard NSApp.modalWindow == nil else { return }
        panel?.show()
    }

    @objc private func togglePause() {
        guard let settingsModel else { return }
        settingsModel.update(\.isCapturePaused, to: !settingsModel.settings.isCapturePaused)
    }

    @objc private func showSettings() {
        guard let settingsModel, let viewModel else { return }
        if settingsWindow == nil {
            let view = SettingsView(
                model: settingsModel,
                history: viewModel,
                showHistory: { [weak self] in self?.showHistory() },
                quit: { [weak self] in self?.quit() }
            )
            settingsWindow = SettingsWindow(content: view)
        }
        settingsModel.refreshLoginItem()
        settingsModel.refreshPasteAccess()
        system.activateApp()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() {
        quitCommand?.run()
    }
}
