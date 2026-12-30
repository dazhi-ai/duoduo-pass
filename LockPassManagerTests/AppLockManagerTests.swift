import XCTest
@testable import LockPassManager

@MainActor
final class AppLockManagerTests: XCTestCase {
    func testMasterPinSetupVerifyLockAndCooldown() throws {
        let secrets = InMemorySecretStore()
        let manager = AppLockManager(secretStore: secrets)

        XCTAssertFalse(manager.hasMasterPin)
        XCTAssertFalse(manager.isUnlocked)

        // Reject invalid length
        XCTAssertThrowsError(try manager.setMasterPin("1234"))

        try manager.setMasterPin("608391")
        XCTAssertTrue(manager.hasMasterPin)
        XCTAssertTrue(manager.isUnlocked)

        manager.lock()
        XCTAssertFalse(manager.isUnlocked)

        let baseNow = Date()
        for attempt in 1...4 {
            let result = manager.verifyMasterPin("000000", now: baseNow)
            XCTAssertEqual(result, .incorrect(remainingBeforeCooldown: 5 - attempt))
        }

        // 5th failed attempt triggers cooldown lockout
        let fifth = manager.verifyMasterPin("000000", now: baseNow)
        if case .lockedOut(let until) = fifth {
            XCTAssertGreaterThan(until, baseNow)
        } else {
            XCTFail("Expected lockout after 5 wrong attempts")
        }

        // Correct PIN works after cooldown expires
        let afterCooldown = baseNow.addingTimeInterval(35)
        XCTAssertEqual(manager.verifyMasterPin("608391", now: afterCooldown), .success)
        XCTAssertTrue(manager.isUnlocked)
        XCTAssertEqual(manager.failedAttempts, 0)
    }

    func testChangeMasterPin() throws {
        let manager = AppLockManager(secretStore: InMemorySecretStore())
        try manager.setMasterPin("112233")

        XCTAssertFalse(try manager.changeMasterPin(currentPin: "999999", newPin: "445566"))
        XCTAssertTrue(try manager.changeMasterPin(currentPin: "112233", newPin: "445566"))

        manager.lock()
        XCTAssertNotEqual(manager.verifyMasterPin("112233"), .success)
        XCTAssertEqual(manager.verifyMasterPin("445566"), .success)
    }
}
