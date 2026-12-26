import Core
import Foundation
import OSLog

/// Interface texts in one language, with English for anything missing.
public struct Localizer: Sendable {
    public let language: AppLanguage
    private let texts: [String: String]

    /// `nil` picks the best match for the languages set in System Settings.
    public init(language: AppLanguage?) {
        let resolved = language ?? Self.systemLanguage()
        self.language = resolved
        let english = Self.load(.english)
        texts = resolved == .english
            ? english
            : english.merging(Self.load(resolved)) { _, translated in translated }
    }

    public func callAsFunction(_ key: StringKey) -> String {
        texts[key.rawValue] ?? key.rawValue
    }

    public func callAsFunction(_ key: StringKey, _ argument: String) -> String {
        self(key).replacingOccurrences(of: "%@", with: argument)
    }

    public static func systemLanguage(preferences: [String] = Locale.preferredLanguages) -> AppLanguage {
        Bundle.preferredLocalizations(
            from: AppLanguage.allCases.map(\.rawValue),
            forPreferences: preferences
        )
        .first
        .flatMap(AppLanguage.init(rawValue:)) ?? .english
    }

    /// The texts of one file, without the English fallback.
    static func load(_ language: AppLanguage) -> [String: String] {
        let url = directory.appendingPathComponent("\(language.rawValue).json")
        do {
            return try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
        } catch {
            Logger(subsystem: "dev.macpastecache.app", category: "Localization")
                .error("Cannot load \(language.rawValue, privacy: .public): \(error, privacy: .public)")
            return [:]
        }
    }

    /// The packaged app keeps the resource bundle in Contents/Resources. The generated
    /// `Bundle.module` does not look there, it only serves tests. It also contains the
    /// absolute build path, so a release must not use it: the path has the user's name.
    /// With `swift run` the bundle is next to the program, which is `resourceURL` there.
    ///
    /// `resourceURL` hides the bundle's layout: a build for one architecture is flat,
    /// a universal one has its files in Contents/Resources.
    private static let directory: URL = {
        let packaged = Bundle.main.resourceURL
            .map { $0.appendingPathComponent("MacPasteCache_Localization.bundle", isDirectory: true) }
            .flatMap(Bundle.init(url:))
        #if DEBUG
        let bundle = packaged ?? .module
        #else
        let bundle = packaged ?? .main
        #endif
        return (bundle.resourceURL ?? bundle.bundleURL).appendingPathComponent("Strings", isDirectory: true)
    }()
}
