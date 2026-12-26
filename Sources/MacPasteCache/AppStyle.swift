import Core
import Localization
import SwiftUI

/// Sizes for one font size. The history panel follows the font size setting, the
/// settings window always uses `settingsWindow`. macOS does not scale SwiftUI text by itself.
struct AppStyle: Equatable {
    let text: CGFloat
    let rowHeight: CGFloat
    let panelWidth: CGFloat

    static let settingsWindow = AppStyle(.medium)
    static let settingsWindowSize = CGSize(width: 540, height: 600)
    static let rowSpacing: CGFloat = 2
    static let panelPadding: CGFloat = 6

    init(_ fontSize: AppFontSize) {
        switch fontSize {
        case .small:
            text = 11; rowHeight = 24; panelWidth = 360
        case .medium:
            text = 13; rowHeight = 28; panelWidth = 420
        case .large:
            text = 16; rowHeight = 34; panelWidth = 500
        }
    }
}

private struct AppStyleKey: EnvironmentKey {
    static let defaultValue = AppStyle(.medium)
}

private struct LocalizerKey: EnvironmentKey {
    static let defaultValue = Localizer(language: .english)
}

extension EnvironmentValues {
    var appStyle: AppStyle {
        get { self[AppStyleKey.self] }
        set { self[AppStyleKey.self] = newValue }
    }

    var localizer: Localizer {
        get { self[LocalizerKey.self] }
        set { self[LocalizerKey.self] = newValue }
    }
}

extension View {
    /// Applies the given sizes and the chosen language with its writing direction.
    @MainActor
    func appearance(_ style: AppStyle, localizer: Localizer) -> some View {
        self
            .font(.system(size: style.text))
            .environment(\.appStyle, style)
            .environment(\.localizer, localizer)
            .environment(\.layoutDirection, localizer.language.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// Small explanation under a setting.
struct Hint: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct Warning: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundColor(.orange)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SectionTitle: View {
    @Environment(\.appStyle) private var style
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text).font(.system(size: style.text, weight: .semibold))
    }
}
