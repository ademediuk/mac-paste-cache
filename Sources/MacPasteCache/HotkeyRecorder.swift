import AppKit
import Carbon.HIToolbox
import Core
import Platform
import SwiftUI

/// A button that shows the shortcut and records a new one after a click.
struct HotkeyRecorder: View {
    @ObservedObject var model: SettingsModel
    @State private var eventMonitor: Any?

    var body: some View {
        Button {
            if model.isRecordingHotkey { model.cancelRecordingHotkey() } else { start() }
        } label: {
            Text(model.isRecordingHotkey ? model.localizer(.hotkeyRecording) : model.hotkeyName)
                .frame(minWidth: 130)
        }
        .help(model.localizer(.hotkeyTip))
        // Recording can also end elsewhere, e.g. when the default shortcut is restored.
        .onChange(of: model.isRecordingHotkey) { isRecording in
            if !isRecording { stopMonitoring() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            model.cancelRecordingHotkey()
        }
        .onDisappear {
            stopMonitoring()
            model.cancelRecordingHotkey()
        }
    }

    private func start() {
        stopMonitoring()
        model.startRecordingHotkey()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let hotkey = Hotkey(event: event)
            Task { @MainActor in record(hotkey) }
            return nil
        }
    }

    private func record(_ hotkey: Hotkey) {
        guard model.isRecordingHotkey else { return }
        if Int(hotkey.keyCode) == kVK_Escape, hotkey.modifiers.isEmpty {
            model.cancelRecordingHotkey()
        } else {
            model.changeHotkey(to: hotkey)
        }
    }

    private func stopMonitoring() {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = nil
    }
}
