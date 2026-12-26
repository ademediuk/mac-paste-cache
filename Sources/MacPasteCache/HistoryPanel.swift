import AppKit
import Carbon.HIToolbox
import Combine
import Core
import SwiftUI

/// A floating panel that takes keyboard input without activating the app,
/// so the previously focused window stays focused and receives ⌘V afterwards.
@MainActor
final class HistoryPanel: NSPanel {
    private let model: HistoryViewModel
    private let settings: SettingsModel
    private var entryCountObserver: AnyCancellable?
    /// Where the panel was opened. It stays there while its height changes.
    private var origin: (pointer: CGPoint, visibleFrame: CGRect)?

    private struct Drag {
        let pointer: CGPoint
        let origin: CGPoint
        /// False while the pointer has moved so little that this may still be a click.
        var isMoving = false
    }

    private var drag: Drag?
    /// Replaced in tests, which must not move the user's pointer.
    var mouseLocation: () -> CGPoint = { NSEvent.mouseLocation }
    private static let dragThreshold: CGFloat = 4

    init(model: HistoryViewModel, settings: SettingsModel) {
        self.model = model
        self.settings = settings
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .popUpMenu
        // Shown on the active Space, including over full-screen apps.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        becomesKeyOnlyIfNeeded = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // The app is not active while the panel is open.
        allowsToolTipsWhenApplicationIsInactive = true
        // macOS must not save the window's state to disk.
        isRestorable = false

        let content = NSHostingView(rootView: HistoryView(model: model, settings: settings))
        // The panel sets its own size.
        content.sizingOptions = []
        contentView = content

        entryCountObserver = model.$entries
            .map(\.count)
            .removeDuplicates()
            .sink { [weak self] count in
                guard let self, self.isVisible, self.drag?.isMoving != true else { return }
                self.updateFrame(entryCount: count)
            }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func toggle() {
        if isVisible { dismiss() } else { show() }
    }

    func show() {
        model.beginSession()
        let mouse = mouseLocation()
        origin = Self.screen(at: mouse).map { (mouse, $0.visibleFrame) }
        updateFrame(entryCount: model.entries.count)
        makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        drag = nil
        guard isVisible else { return }
        orderOut(nil)
    }

    /// Clicking anywhere else closes the panel.
    override func resignKey() {
        super.resignKey()
        dismiss()
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown:
            if handleKey(event) { return }
        case .leftMouseDown:
            drag = Drag(pointer: mouseLocation(), origin: frame.origin)
        case .leftMouseDragged:
            if movePanel(with: event) { return }
        case .leftMouseUp:
            if finishDrag() { return }
        default:
            break
        }
        super.sendEvent(event)
    }

    /// Shortcuts go to the key window before the main menu. The menu belongs to the settings
    /// window: here ⌘Q, meant for the app behind the panel, would quit this one and erase
    /// the history. All ⌘ shortcuts are stopped, because letters depend on the layout.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, event.modifierFlags.contains(.command) else {
            return super.performKeyEquivalent(with: event)
        }
        if event.charactersIgnoringModifiers == "," { return false }
        _ = handleKey(event)
        return true
    }

    // MARK: - Dragging

    /// The panel can be dragged by any point. The scroll bar handles its own drags,
    /// they never arrive here. Returns false while the event may still be part of a click.
    private func movePanel(with event: NSEvent) -> Bool {
        guard var drag else { return false }
        let pointer = mouseLocation()
        let dx = pointer.x - drag.pointer.x
        let dy = pointer.y - drag.pointer.y
        if !drag.isMoving {
            guard hypot(dx, dy) >= Self.dragThreshold else { return false }
            drag.isMoving = true
            self.drag = drag
            cancelClick(event)
        }
        setFrameOrigin(CGPoint(x: drag.origin.x + dx, y: drag.origin.y + dy))
        return true
    }

    /// Ends the click that began the drag outside the panel, so that no entry is chosen.
    private func cancelClick(_ event: NSEvent) {
        guard let mouseUp = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: CGPoint(x: -10_000, y: -10_000),
            modifierFlags: event.modifierFlags,
            timestamp: event.timestamp,
            windowNumber: windowNumber,
            context: nil,
            eventNumber: event.eventNumber,
            clickCount: 1,
            pressure: 0
        ) else { return }
        super.sendEvent(mouseUp)
    }

    /// Saves the new place. Returns false if the panel was not dragged.
    private func finishDrag() -> Bool {
        defer { drag = nil }
        guard drag?.isMoving == true else { return false }
        let pointer = mouseLocation()
        guard let visibleFrame = Self.screen(at: pointer)?.visibleFrame,
              let position = PanelLayout.position(of: frame, in: visibleFrame)
        else { return true }
        origin = (pointer, visibleFrame)
        settings.savePanelPosition(position)
        // Brings the panel back if it was dropped partly off the screen.
        updateFrame(entryCount: model.entries.count)
        return true
    }

    private static func screen(at point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_UpArrow:
            model.moveSelection(by: -1)
        case kVK_DownArrow:
            model.moveSelection(by: 1)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            model.confirmSelection()
        case kVK_Escape:
            dismiss()
        default:
            return false
        }
        return true
    }

    /// Places the panel on the screen with the mouse pointer, as chosen in settings.
    private func updateFrame(entryCount: Int) {
        guard let origin else { return }
        let style = AppStyle(settings.settings.fontSize)
        let height = PanelLayout.height(
            entryCount: entryCount,
            visibleItems: settings.settings.visibleItemCount,
            rowHeight: style.rowHeight,
            spacing: AppStyle.rowSpacing,
            padding: AppStyle.panelPadding
        )
        let frame = PanelLayout.frame(
            placement: settings.settings.panelPlacement,
            size: CGSize(width: style.panelWidth, height: height),
            visibleFrame: origin.visibleFrame,
            pointer: origin.pointer,
            position: settings.settings.panelPosition
        )
        setFrame(frame, display: true)
    }
}
