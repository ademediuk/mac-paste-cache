import AppKit
import Combine
import Core
import SwiftUI

/// The settings window. Its size is fixed, but never exceeds the screen: the tabs
/// scroll, and the buttons below them stay visible.
@MainActor
final class SettingsWindow: NSWindow {
    private var observers: Set<AnyCancellable> = []

    init(content: SettingsView) {
        super.init(
            contentRect: CGRect(origin: .zero, size: AppStyle.settingsWindowSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: true
        )
        title = "Mac Paste Cache"
        isReleasedWhenClosed = false
        // macOS must not save the window's state to disk.
        isRestorable = false

        let hostingView = NSHostingView(rootView: content)
        // The window sets its own size.
        hostingView.sizingOptions = []
        contentView = hostingView
        center()
        fitToScreen()

        // Another resolution, or the Dock was moved or resized.
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .merge(with: NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification, object: self))
            .sink { [weak self] _ in self?.fitToScreen() }
            .store(in: &observers)
    }

    private func fitToScreen() {
        guard let visibleFrame = (screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = frameRect(forContentRect: CGRect(origin: .zero, size: AppStyle.settingsWindowSize)).size
        let target = WindowLayout.frame(resizing: frame, to: size, visibleFrame: visibleFrame)
        // A window that already has the right size is left where the user put it.
        guard target.size != frame.size else { return }
        setFrame(target, display: true)
    }
}
