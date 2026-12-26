import Core
import SwiftUI

/// The "General" tab: saving, the keyboard shortcut and startup.
struct GeneralSettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let text = model.localizer
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { !model.settings.isCapturePaused },
                    set: { model.update(\.isCapturePaused, to: !$0) }
                )) {
                    Text(text(.captureToggle))
                    Hint(text(model.settings.isCapturePaused ? .captureOff : .captureOn))
                }
                .help(text(.captureTip))
                if model.isClipboardAccessDenied {
                    Warning(text(.captureDenied))
                }
            }

            Section {
                LabeledContent {
                    HotkeyRecorder(model: model)
                } label: {
                    Text(text(.hotkeyOpen))
                    Hint(text(.hotkeyHint))
                }
                if !model.isPasteAllowed {
                    Warning(text(.pasteNotAllowed))
                    Button(text(.launchOpenSettings)) { model.openPasteSettings() }
                }
                if let problem = model.hotkeyProblem {
                    Warning(model.message(for: problem))
                }
                if model.settings.hotkey != .default {
                    Button(text(.hotkeyReset)) { model.changeHotkey(to: .default) }
                }
            } header: {
                SectionTitle(text(.hotkeySection))
            }

            Section {
                Toggle(isOn: Binding(
                    get: { model.loginItemStatus == .enabled || model.loginItemStatus == .requiresApproval },
                    set: { model.setLaunchAtLogin($0) }
                )) {
                    Text(text(.launchAtLogin))
                    if model.loginItemStatus == .unavailable {
                        Hint(text(.launchUnavailable))
                    }
                }
                .disabled(model.loginItemStatus == .unavailable)
                if model.loginItemStatus == .requiresApproval {
                    Warning(text(.launchApproval))
                    Button(text(.launchOpenSettings)) { model.openLoginItemsSettings() }
                }
                if let error = model.loginItemError {
                    Warning(text(.launchFailed, error))
                }
                Toggle(text(.launchShowWindow), isOn: model.binding(\.showsWindowAtLaunch))
            } header: {
                SectionTitle(text(.launchSection))
            }
        }
        .formStyle(.grouped)
    }
}
