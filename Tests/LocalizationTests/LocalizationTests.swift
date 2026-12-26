import Core
@testable import Localization
import XCTest

final class LocalizationTests: XCTestCase {
    func testEveryLanguageHasExactlyAllTexts() {
        let expected = Set(StringKey.allCases.map(\.rawValue))
        XCTAssertEqual(AppLanguage.allCases.count, 20)
        for language in AppLanguage.allCases {
            let texts = Localizer.load(language)
            XCTAssertEqual(Set(texts.keys), expected, language.rawValue)
            for (key, text) in texts {
                XCTAssertFalse(
                    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "\(language.rawValue).\(key)"
                )
            }
        }
    }

    func testPlaceholdersMatchEnglish() {
        func placeholders(_ text: String?) -> Int {
            (text ?? "").components(separatedBy: "%@").count - 1
        }
        let english = Localizer.load(.english)
        for language in AppLanguage.allCases {
            for (key, text) in Localizer.load(language) {
                XCTAssertEqual(placeholders(text), placeholders(english[key]), "\(language.rawValue).\(key)")
            }
        }
    }

    func testArgumentIsInserted() {
        XCTAssertEqual(Localizer(language: .german)(.historyCount, "5"), "Einträge im Verlauf: 5")
    }

    func testSystemLanguage() {
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["ru-GE", "en-GE"]), .russian)
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["en-GE", "ru-GE"]), .english)
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["pt-PT"]), .portuguese)
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["zh-Hant-TW"]), .chineseTraditional)
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["zh-Hans-CN"]), .chineseSimplified)
        XCTAssertEqual(Localizer.systemLanguage(preferences: ["ka-GE"]), .english, "no Georgian texts")
    }
}
