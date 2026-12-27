import AppKit
import Core
import Localization
@testable import MacPasteCache
import XCTest

@MainActor
final class QuitCommandTests: XCTestCase {
    private var questions = 0
    private var quits = 0

    private func makeCommand(_ settings: SettingsModel, answer: QuitAnswer) -> QuitCommand {
        QuitCommand(
            settings: settings,
            ask: { [unowned self] _ in
                questions += 1
                return answer
            },
            terminate: { [unowned self] in quits += 1 }
        )
    }

    func testConfirmingQuits() throws {
        let settings = try SettingsModel.inMemory()
        makeCommand(settings, answer: QuitAnswer(isConfirmed: true, isLastTime: false)).run()
        XCTAssertEqual(questions, 1)
        XCTAssertEqual(quits, 1)
        XCTAssertTrue(settings.settings.confirmsQuit, "asks again next time")
    }

    func testCancelKeepsAppRunning() throws {
        let settings = try SettingsModel.inMemory()
        let command = makeCommand(settings, answer: QuitAnswer(isConfirmed: false, isLastTime: false))
        command.run()
        XCTAssertEqual(quits, 0)
        command.run()
        XCTAssertEqual(questions, 2, "the dialog can be opened again")
    }

    func testDoNotAskAgainIsRemembered() throws {
        let defaults = try XCTUnwrap(MemoryDefaults(suiteName: "MacPasteCacheTests-memory"))
        makeCommand(try .inMemory(defaults), answer: QuitAnswer(isConfirmed: true, isLastTime: true)).run()
        XCTAssertEqual(quits, 1)

        // As after a restart of the app.
        let settings = try SettingsModel.inMemory(defaults)
        makeCommand(settings, answer: QuitAnswer(isConfirmed: false, isLastTime: false)).run()
        XCTAssertEqual(questions, 1, "no second question")
        XCTAssertEqual(quits, 2)
    }

    func testDoNotAskAgainIsIgnoredAfterCancel() throws {
        let settings = try SettingsModel.inMemory()
        makeCommand(settings, answer: QuitAnswer(isConfirmed: false, isLastTime: true)).run()
        XCTAssertEqual(quits, 0)
        XCTAssertTrue(settings.settings.confirmsQuit)
    }

    func testQuitsAtOnceAfterDoNotAskAgain() throws {
        let settings = try SettingsModel.inMemory()
        settings.update(\.confirmsQuit, to: false)
        makeCommand(settings, answer: QuitAnswer(isConfirmed: false, isLastTime: false)).run()
        XCTAssertEqual([questions, quits], [0, 1])
    }

    func testQuitWhileDialogIsOpenIsIgnored() throws {
        var command: QuitCommand?
        command = QuitCommand(
            settings: try .inMemory(),
            ask: { [unowned self] _ in
                questions += 1
                if questions == 1 { command?.run() }
                return QuitAnswer(isConfirmed: true, isLastTime: false)
            },
            terminate: { [unowned self] in quits += 1 }
        )
        command?.run()
        XCTAssertEqual([questions, quits], [1, 1])
    }

    func testDialogUsesChosenLanguage() throws {
        let settings = try SettingsModel.inMemory()
        settings.update(\.language, to: .german)
        var language: AppLanguage?
        QuitCommand(
            settings: settings,
            ask: {
                language = $0.language
                return QuitAnswer(isConfirmed: false, isLastTime: false)
            },
            terminate: {}
        ).run()
        XCTAssertEqual(language, .german)
    }
}

@MainActor
final class QuitDialogTests: XCTestCase {
    private func answer(clicking button: Int, checksBox: Bool = false) -> QuitAnswer {
        NSApplication.shared.setActivationPolicy(.accessory)
        let alert = QuitDialog.makeAlert(Localizer(language: .english))
        let click = Timer(timeInterval: 0.1, repeats: false) { _ in
            Task { @MainActor in
                if checksBox { alert.suppressionButton?.performClick(nil) }
                alert.buttons[button].performClick(nil)
            }
        }
        // A failed click must not leave the tests waiting for a person.
        let timeout = Timer(timeInterval: 5, repeats: false) { _ in
            Task { @MainActor in NSApp.abortModal() }
        }
        for timer in [click, timeout] { RunLoop.main.add(timer, forMode: .common) }
        defer { timeout.invalidate() }
        return QuitDialog.run(alert)
    }

    func testButtonsAndCheckbox() {
        XCTAssertEqual(answer(clicking: 0), QuitAnswer(isConfirmed: true, isLastTime: false))
        XCTAssertEqual(answer(clicking: 0, checksBox: true), QuitAnswer(isConfirmed: true, isLastTime: true))
        XCTAssertEqual(answer(clicking: 1), QuitAnswer(isConfirmed: false, isLastTime: false))
    }

    func testTextsAndKeysInEveryLanguage() {
        for language in AppLanguage.allCases {
            let text = Localizer(language: language)
            let alert = QuitDialog.makeAlert(text)
            XCTAssertEqual(alert.messageText, text(.quitTitle))
            XCTAssertEqual(alert.informativeText, text(.quitMessage))
            XCTAssertEqual(alert.buttons.map(\.title), [text(.quit), text(.cancel)])
            XCTAssertEqual(alert.buttons.map(\.keyEquivalent), ["\r", "\u{1b}"], language.rawValue)
            XCTAssertEqual(alert.suppressionButton?.title, text(.quitDoNotAsk))
            XCTAssertEqual(alert.suppressionButton?.state, .off)
        }
    }
}
