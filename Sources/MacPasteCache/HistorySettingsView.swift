import Core
import SwiftUI

struct HistorySettingsView: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var history: HistoryViewModel
    @State private var isConfirmingClear = false

    private static let limits = [25, 50, 100, 250, 500, 1000]
    private static let entrySizes = [10_240, 102_400, 1_048_576]

    var body: some View {
        let text = model.localizer
        Form {
            Section {
                Picker(selection: model.binding(\.historyLimit)) {
                    ForEach(options(Self.limits, including: model.settings.historyLimit), id: \.self) {
                        Text(String($0)).tag($0)
                    }
                } label: {
                    Text(text(.historyLimit))
                    Hint(text(.historyLimitHint))
                }
                Picker(selection: model.binding(\.maxEntryBytes)) {
                    ForEach(options(Self.entrySizes, including: model.settings.maxEntryBytes), id: \.self) {
                        Text(sizeName($0)).tag($0)
                    }
                } label: {
                    Text(text(.historyEntrySize))
                    Hint(text(.historyEntrySizeHint))
                }
            }

            Section {
                LabeledContent {
                    Button(text(.clear), role: .destructive) { isConfirmingClear = true }
                        .disabled(!history.canClear)
                } label: {
                    Text(text(.historyCount, String(history.entries.count)))
                    Hint(text(.historyMemoryOnly))
                }
                .confirmationDialog(text(.clearTitle), isPresented: $isConfirmingClear) {
                    Button(text(.clearConfirm), role: .destructive) { history.clear() }
                    Button(text(.cancel), role: .cancel) {}
                } message: {
                    Text(text(.clearMessage))
                }
            }
        }
        .formStyle(.grouped)
    }

    /// Keeps the picker valid if the stored value is not one of the presets.
    private func options(_ presets: [Int], including current: Int) -> [Int] {
        Set(presets + [current]).sorted()
    }

    private func sizeName(_ bytes: Int) -> String {
        bytes >= 1_048_576
            ? model.localizer(.unitMB, String(bytes / 1_048_576))
            : model.localizer(.unitKB, String(bytes / 1024))
    }
}
