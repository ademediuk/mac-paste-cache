@testable import MacPasteCache
import XCTest

final class AppInfoTests: XCTestCase {
    func testVersionAndBuildComeFromInfoPlist() {
        let info = AppInfo(info: ["CFBundleShortVersionString": "1.2.3", "CFBundleVersion": "45"])
        XCTAssertEqual(info.version, "1.2.3")
        XCTAssertEqual(info.build, "45")
    }

    func testMissingValuesAreNotInvented() {
        let info = AppInfo(info: [:])
        XCTAssertNil(info.version)
        XCTAssertNil(info.build)
    }
}
