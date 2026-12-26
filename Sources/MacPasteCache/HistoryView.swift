import Core
import SwiftUI

struct HistoryView: View {
    @ObservedObject var model: HistoryViewModel
    @ObservedObject var settings: SettingsModel

    var body: some View {
        Group {
            if model.entries.isEmpty {
                emptyMessage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if model.writeFailed {
                Warning(settings.localizer(.writeFailed))
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial)
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .appearance(AppStyle(settings.settings.fontSize), localizer: settings.localizer)
    }

    @ViewBuilder
    private var emptyMessage: some View {
        if settings.isClipboardAccessDenied {
            Warning(settings.localizer(.captureDenied))
                .padding(AppStyle.panelPadding)
        } else {
            Text(settings.localizer(.historyEmpty))
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: AppStyle.rowSpacing) {
                    ForEach(model.entries) { entry in
                        EntryRow(entry: entry, isSelected: entry.id == model.selectedID)
                            .id(entry.id)
                            .contentShape(Rectangle())
                            .onTapGesture { model.choose(entry) }
                    }
                }
                .padding(AppStyle.panelPadding)
            }
            .onChange(of: model.selectedID) { id in
                if let id { proxy.scrollTo(id) }
            }
            // A new scroll view for each opening, so that it starts at the top.
            .id(model.session)
        }
    }
}

struct EntryRow: View {
    @Environment(\.appStyle) private var style
    let entry: ClipEntry
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(Self.preview(of: entry.content))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if entry.isPinned {
                Image(systemName: "pin.fill")
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: style.rowHeight)
        .foregroundColor(isSelected ? .white : .primary)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .help(String(entry.content.prefix(500)))
    }

    /// The start of the text on one line. Long texts are cut before layout.
    static func preview(of content: String) -> String {
        content
            .drop(while: \.isWhitespace)
            .prefix(300)
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ⏎ ")
    }
}
