import XCTest
@testable import Tapcard

final class UpdateCheckerTests: XCTestCase {
    private func release(_ version: String, minimum: String? = nil) -> UpdateChecker.Release {
        .init(version: version, minimumOsVersion: minimum, trackViewUrl: nil)
    }

    func testANewerStoreVersionMustBeInstalled() {
        XCTAssertTrue(UpdateChecker.mustUpdate(to: release("1.10.0"), installed: "1.9.5", system: "18.0"))
        XCTAssertFalse(UpdateChecker.mustUpdate(to: release("1.9.5"), installed: "1.9.5", system: "18.0"))
        XCTAssertFalse(UpdateChecker.mustUpdate(to: release("1.9.4"), installed: "1.9.5", system: "18.0"))
    }

    func testAnIPhoneTooOldForTheNewVersionIsNotLockedOut() {
        XCTAssertFalse(UpdateChecker.mustUpdate(to: release("2.0", minimum: "26.0"), installed: "1.9.5", system: "18.6"))
    }
}
