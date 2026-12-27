import AppKit
import Localization

struct QuitAnswer: Equatable {
    let isConfirmed: Bool
    let isLastTime: Bool
}

/// Logging out and shutting down do not come through here, so the dialog never blocks them.
@MainActor
final class QuitCommand {
    private let settings: SettingsModel
    private let ask: @MainActor (Localizer) -> QuitAnswer
    private let terminate: @MainActor () -> Void
    private var isAsking = false

    init(
        settings: SettingsModel,
        ask: @escaping @MainActor (Localizer) -> QuitAnswer,
        terminate: @escaping @MainActor () -> Void
    ) {
        self.settings = settings
        self.ask = ask
        self.terminate = terminate
    }

    func run() {
        // The menus still work while the dialog is open.
        guard !isAsking else { return }
        guard settings.settings.confirmsQuit else { return terminate() }

        isAsking = true
        let answer = ask(settings.localizer)
        isAsking = false
        // "Do not ask again" does not count with Cancel: the next click would quit at once.
        guard answer.isConfirmed else { return }
        if answer.isLastTime { settings.update(\.confirmsQuit, to: false) }
        terminate()
    }
}

@MainActor
enum QuitDialog {
    static func ask(_ text: Localizer) -> QuitAnswer {
        let previousApp = NSWorkspace.shared.frontmostApplication
        NSApp.activate(ignoringOtherApps: true)
        let answer = run(makeAlert(text))
        // Without this the user's window would not get the keyboard back after Cancel.
        if !answer.isConfirmed, let previousApp, previousApp != .current {
            previousApp.activate(options: .activateIgnoringOtherApps)
        }
        return answer
    }

    static func makeAlert(_ text: Localizer) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = text(.quitTitle)
        alert.informativeText = text(.quitMessage)
        alert.addButton(withTitle: text(.quit))
        // AppKit assigns Esc only to a button with the English title "Cancel".
        alert.addButton(withTitle: text(.cancel)).keyEquivalent = "\u{1b}"
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = text(.quitDoNotAsk)
        return alert
    }

    static func run(_ alert: NSAlert) -> QuitAnswer {
        let isConfirmed = alert.runModal() == .alertFirstButtonReturn
        return QuitAnswer(isConfirmed: isConfirmed, isLastTime: alert.suppressionButton?.state == .on)
    }
}
