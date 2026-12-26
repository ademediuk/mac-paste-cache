import AppKit
import Localization
import SwiftUI

/// Version details from Info.plist, which `scripts/build-app.sh` writes.
struct AppInfo: Equatable {
    /// The Download section of the README, which always links to the latest version.
    static let downloadsURL = URL(string: "https://github.com/ademediuk/mac-paste-cache#download")!

    /// `nil` with `swift run`, which has no Info.plist.
    let version: String?
    let build: String?

    init(info: [String: Any]) {
        version = info["CFBundleShortVersionString"] as? String
        build = info["CFBundleVersion"] as? String
    }

    static let current = AppInfo(info: Bundle.main.infoDictionary ?? [:])
}

struct AboutView: View {
    @Environment(\.localizer) private var text
    @Environment(\.appStyle) private var style
    var info = AppInfo.current

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text(verbatim: "Mac Paste Cache")
                .font(.system(size: style.text + 7, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 4) {
                Text(text(.aboutVersion, info.version ?? "–"))
                Text(text(.aboutBuild, info.build ?? "–"))
                    .foregroundColor(.secondary)
            }
            // Useful in bug reports.
            .textSelection(.enabled)
            Link(text(.aboutDownloads), destination: AppInfo.downloadsURL)
                // Otherwise it looks like the plain text above it.
                .foregroundColor(.accentColor)
                .help(AppInfo.downloadsURL.absoluteString)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
