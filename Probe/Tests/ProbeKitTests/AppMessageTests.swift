import XCTest
@testable import ProbeKit

final class AppMessageTests: XCTestCase {
    func testReasonsNameTheSite() {
        XCTAssertEqual(
            AppMessage(["type": "confirm-owner", "action": "use-passkey", "site": "webauthn.io"]),
            .confirmOwner(reason: "sign in to webauthn.io with your passkey"))
        XCTAssertEqual(
            AppMessage(["type": "confirm-owner", "action": "save-passkey", "site": "webauthn.io"]),
            .confirmOwner(reason: "save a passkey for webauthn.io"))
        XCTAssertEqual(
            AppMessage(["type": "confirm-owner", "action": "fill", "site": "webauthn.io"]),
            .confirmOwner(reason: "fill in what you saved in Bramble on webauthn.io"))
    }

    func testLockNews() {
        XCTAssertEqual(AppMessage(["type": "lock-state", "locked": true]), .vault(isLocked: true))
        XCTAssertEqual(AppMessage(["type": "lock-state", "locked": false]), .vault(isLocked: false))
    }

    func testAnythingElseIsRefused() {
        XCTAssertNil(AppMessage("confirm-owner"))
        XCTAssertNil(AppMessage(["type": "confirm-owner"]))
        XCTAssertNil(AppMessage(["type": "confirm-owner", "action": "delete", "site": "webauthn.io"]))
        XCTAssertNil(AppMessage(["type": "confirm-owner", "action": "fill", "site": ""]))
        XCTAssertNil(AppMessage(["type": "lock-state"]))
    }
}
