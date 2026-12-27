import Core
import SwiftUI

enum SettingsTab: Hashable {
    case general, history, appearance, help, about
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    let history: HistoryViewModel
    let showHistory: () -> Void
    let quit: () -> Void
    @State var tab: SettingsTab = .general
    /// Set by the window, which shows the question.
    var askToClear: () -> Void = {}

    var body: some View {
        let text = model.localizer
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                GeneralSettingsView(model: model)
                    .tabItem { Text(text(.tabGeneral)) }
                    .tag(SettingsTab.general)
                HistorySettingsView(model: model, history: history, askToClear: askToClear)
                    .tabItem { Text(text(.tabHistory)) }
                    .tag(SettingsTab.history)
                AppearanceSettingsView(model: model)
                    .tabItem { Text(text(.tabAppearance)) }
                    .tag(SettingsTab.appearance)
                HelpView(hotkey: model.hotkeyName)
                    .tabItem { Text(text(.tabHelp)) }
                    .tag(SettingsTab.help)
                AboutView()
                    .tabItem { Text(text(.tabAbout)) }
                    .tag(SettingsTab.about)
            }
            .padding([.horizontal, .top], 12)

            HStack {
                Button(text(.quit), action: quit)
                Spacer()
                Button(text(.openHistory), action: showHistory)
                    .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appearance(.settingsWindow, localizer: model.localizer)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // The user may have changed these in System Settings.
            model.refreshLoginItem()
            model.refreshPasteAccess()
        }
    }
}
