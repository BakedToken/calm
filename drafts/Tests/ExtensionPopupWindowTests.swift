import XCTest
@testable import ProbeKit

@MainActor
final class ExtensionPopupWindowTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1500, height: 900)

    /// WebKit gives NaN for whatever the extension left out. A window with a NaN size crashes.
    func testFillsInMissingSizes() {
        let missing = CGRect(x: CGFloat.nan, y: .nan, width: .nan, height: .nan)

        XCTAssertEqual(
            ExtensionPopupWindow.usableFrame(from: missing, on: screen),
            CGRect(x: 500, y: 130, width: 500, height: 640))
        XCTAssertEqual(
            ExtensionPopupWindow.usableFrame(from: .null, on: screen),
            CGRect(x: 500, y: 130, width: 500, height: 640))
    }

    func testKeepsGivenSizes() {
        let given = CGRect(x: 40, y: 60, width: 500, height: 600)

        XCTAssertEqual(ExtensionPopupWindow.usableFrame(from: given, on: screen), given)
    }
}
