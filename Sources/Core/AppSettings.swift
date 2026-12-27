import Foundation

public struct AppSettings: Sendable, Equatable {
    public static let historyLimitRange = 10...1000
    public static let visibleItemRange = 3...20
    public static let entrySizeRange = 1_024...CapturePolicy.defaultMaxBytes

    public var hotkey: Hotkey
    /// Pinned entries and open tasks do not count towards the limit.
    public var historyLimit: Int {
        didSet { historyLimit = historyLimit.clamped(to: Self.historyLimitRange) }
    }
    public var maxEntryBytes: Int {
        didSet { maxEntryBytes = maxEntryBytes.clamped(to: Self.entrySizeRange) }
    }
    public var isCapturePaused: Bool
    public var showsWindowAtLaunch: Bool
    public var confirmsQuit: Bool
    /// `nil` follows the system language.
    public var language: AppLanguage?
    public var theme: AppTheme
    public var fontSize: AppFontSize
    public var panelPlacement: PanelPlacement
    public var panelPosition: PanelPosition?
    public var visibleItemCount: Int {
        didSet { visibleItemCount = visibleItemCount.clamped(to: Self.visibleItemRange) }
    }

    public init(
        hotkey: Hotkey = .default,
        historyLimit: Int = 1000,
        maxEntryBytes: Int = CapturePolicy.defaultMaxBytes,
        isCapturePaused: Bool = false,
        showsWindowAtLaunch: Bool = true,
        confirmsQuit: Bool = true,
        language: AppLanguage? = nil,
        theme: AppTheme = .system,
        fontSize: AppFontSize = .medium,
        panelPlacement: PanelPlacement = .pointer,
        panelPosition: PanelPosition? = nil,
        visibleItemCount: Int = 10
    ) {
        self.hotkey = hotkey.isAllowed ? hotkey : .default
        self.historyLimit = historyLimit.clamped(to: Self.historyLimitRange)
        self.maxEntryBytes = maxEntryBytes.clamped(to: Self.entrySizeRange)
        self.isCapturePaused = isCapturePaused
        self.showsWindowAtLaunch = showsWindowAtLaunch
        self.confirmsQuit = confirmsQuit
        self.language = language
        self.theme = theme
        self.fontSize = fontSize
        self.panelPlacement = panelPlacement
        self.panelPosition = panelPosition
        self.visibleItemCount = visibleItemCount.clamped(to: Self.visibleItemRange)
    }
}

@MainActor
public final class SettingsStore {
    private enum Key {
        static let hotkeyCode = "hotkeyCode"
        static let hotkeyModifiers = "hotkeyModifiers"
        static let historyLimit = "historyLimit"
        static let maxEntryBytes = "maxEntryBytes"
        static let isCapturePaused = "isCapturePaused"
        static let showsWindowAtLaunch = "showsWindowAtLaunch"
        static let confirmsQuit = "confirmsQuit"
        static let language = "language"
        static let theme = "theme"
        static let fontSize = "fontSize"
        static let panelPlacement = "panelPlacement"
        static let panelPositionX = "panelPositionX"
        static let panelPositionY = "panelPositionY"
        static let visibleItemCount = "visibleItemCount"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        let fallback = AppSettings()
        return AppSettings(
            hotkey: loadHotkey() ?? fallback.hotkey,
            historyLimit: value(Key.historyLimit) ?? fallback.historyLimit,
            maxEntryBytes: value(Key.maxEntryBytes) ?? fallback.maxEntryBytes,
            isCapturePaused: value(Key.isCapturePaused) ?? fallback.isCapturePaused,
            showsWindowAtLaunch: value(Key.showsWindowAtLaunch) ?? fallback.showsWindowAtLaunch,
            confirmsQuit: value(Key.confirmsQuit) ?? fallback.confirmsQuit,
            language: choice(Key.language),
            theme: choice(Key.theme) ?? fallback.theme,
            fontSize: choice(Key.fontSize) ?? fallback.fontSize,
            panelPlacement: choice(Key.panelPlacement) ?? fallback.panelPlacement,
            panelPosition: loadPanelPosition(),
            visibleItemCount: value(Key.visibleItemCount) ?? fallback.visibleItemCount
        )
    }

    public func save(_ settings: AppSettings) {
        defaults.set(Int(settings.hotkey.keyCode), forKey: Key.hotkeyCode)
        defaults.set(settings.hotkey.modifiers.rawValue, forKey: Key.hotkeyModifiers)
        defaults.set(settings.historyLimit, forKey: Key.historyLimit)
        defaults.set(settings.maxEntryBytes, forKey: Key.maxEntryBytes)
        defaults.set(settings.isCapturePaused, forKey: Key.isCapturePaused)
        defaults.set(settings.showsWindowAtLaunch, forKey: Key.showsWindowAtLaunch)
        defaults.set(settings.confirmsQuit, forKey: Key.confirmsQuit)
        // A nil value removes the key. The same goes for the panel position.
        defaults.set(settings.language?.rawValue, forKey: Key.language)
        defaults.set(settings.theme.rawValue, forKey: Key.theme)
        defaults.set(settings.fontSize.rawValue, forKey: Key.fontSize)
        defaults.set(settings.panelPlacement.rawValue, forKey: Key.panelPlacement)
        defaults.set(settings.panelPosition?.x, forKey: Key.panelPositionX)
        defaults.set(settings.panelPosition?.y, forKey: Key.panelPositionY)
        defaults.set(settings.visibleItemCount, forKey: Key.visibleItemCount)
    }

    private func loadHotkey() -> Hotkey? {
        guard let code: Int = value(Key.hotkeyCode),
              let keyCode = UInt32(exactly: code),
              let modifiers: Int = value(Key.hotkeyModifiers)
        else { return nil }
        return Hotkey(keyCode: keyCode, modifiers: HotkeyModifiers(rawValue: modifiers))
    }

    private func loadPanelPosition() -> PanelPosition? {
        guard let x: Double = value(Key.panelPositionX),
              let y: Double = value(Key.panelPositionY)
        else { return nil }
        return PanelPosition(x: x, y: y)
    }

    private func choice<T: RawRepresentable>(_ key: String) -> T? where T.RawValue == String {
        defaults.string(forKey: key).flatMap(T.init(rawValue:))
    }

    private func value<T>(_ key: String) -> T? {
        defaults.object(forKey: key) as? T
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
