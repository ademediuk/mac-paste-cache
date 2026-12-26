import Localization
import SwiftUI

/// The built-in guide. It describes only what the app already does.
struct HelpView: View {
    @Environment(\.localizer) private var text
    @Environment(\.appStyle) private var style
    let hotkey: String

    private static let topics: [(StringKey, StringKey)] = [
        (.helpPasteTitle, .helpPasteBody),
        (.helpSkipTitle, .helpSkipBody),
        (.helpMemoryTitle, .historyMemoryOnly),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Self.topics, id: \.0) { title, body in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(text(title))
                            .font(.system(size: style.text + 1, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(text(body, hotkey))
                            .lineSpacing(3)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
