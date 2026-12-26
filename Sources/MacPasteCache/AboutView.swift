import AppKit
import Localization
import SwiftUI

/// Version details from Info.plist, which `scripts/build-app.sh` writes.
struct AppInfo: Equatable {
    // Sections of the README. Download always links to the latest version.
    static let downloadURL = readme("download")
    static let featuresURL = readme("features")
    static let privacyURL = readme("privacy")

    private static func readme(_ section: String) -> URL {
        URL(string: "https://github.com/ademediuk/mac-paste-cache#\(section)")!
    }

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
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(verbatim: "Mac Paste Cache")
                    .font(.system(size: style.text + 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(text(.aboutTagline))
                    .font(.system(size: style.text + 2))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                link(.aboutDownload, AppInfo.downloadURL)
                separator
                link(.aboutFeatures, AppInfo.featuresURL)
                separator
                link(.aboutPrivacy, AppInfo.privacyURL)
            }
            VStack(spacing: 4) {
                Text(text(.aboutVersion, info.version ?? "–"))
                Text(text(.aboutBuild, info.build ?? "–"))
                    .foregroundColor(.secondary)
            }
            // Useful in bug reports.
            .textSelection(.enabled)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var separator: some View {
        Text(verbatim: "·")
            .foregroundColor(.secondary)
            .accessibilityHidden(true)
    }

    private func link(_ title: StringKey, _ url: URL) -> some View {
        Link(text(title), destination: url)
            // Otherwise it looks like plain text.
            .foregroundColor(.accentColor)
            .help(url.absoluteString)
    }
}
