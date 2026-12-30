import XCTest
@testable import LockPassManager

@MainActor
final class AccountSplitVaultTests: XCTestCase {
    func testAccountMaskingForPhoneEmailAndUsername() {
        XCTAssertEqual(AccountIdentifierMasker.mask("13812345678"), "138****5678")
        XCTAssertEqual(AccountIdentifierMasker.mask("328087666@qq.com"), "328***@qq.com")
        XCTAssertEqual(AccountIdentifierMasker.mask("ab@test.com"), "a***@test.com")
        XCTAssertEqual(AccountIdentifierMasker.mask("zhangsan99"), "zh***99")
    }

    func testSplitStorageEmailExcludesAccountAndPurgesLocalPasswordImmediately() throws {
        let storage = InMemoryVaultStorage()
        let secrets = InMemorySecretStore()
        let vault = VaultViewModel(
            storage: storage,
            secretStore: secrets,
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: true)
        )

        var prefs = vault.preferences
        prefs.primaryRecipientEmail = "328087666@qq.com"
        vault.savePreferences(prefs)

        // 1. Register platform + account + password
        let record = try vault.addAccountRecord(
            platformName: "招商银行",
            accountIdentifier: "13812345678",
            password: "Bank#2026Strong!",
            note: "储蓄卡网银"
        )
        XCTAssertTrue(record.recordCode.hasPrefix("PW-"))
        XCTAssertEqual(record.status, .pendingEmailPurge)
        XCTAssertEqual(record.maskedAccount, "138****5678")
        let tempSecretID = try XCTUnwrap(record.tempPasswordSecretID)
        XCTAssertEqual(try secrets.loadSecret(forKey: tempSecretID), "Bank#2026Strong!")

        // 2. Build split-storage email -> MUST contain recordCode, platform, password, and NEVER contain account!
        let draft = try vault.makeAccountSplitMailDraft(for: record.id)
        XCTAssertEqual(draft.recipients, ["328087666@qq.com"])
        XCTAssertTrue(draft.subject.contains(record.recordCode))
        XCTAssertTrue(draft.subject.contains("招商银行"))
        XCTAssertTrue(draft.body.contains(record.recordCode))
        XCTAssertTrue(draft.body.contains("招商银行"))
        XCTAssertTrue(draft.body.contains("Bank#2026Strong!"))
        XCTAssertFalse(draft.body.contains("13812345678"))
        XCTAssertFalse(draft.subject.contains("13812345678"))

        // 3. Confirm email sent -> local Keychain password MUST be physically deleted immediately!
        vault.completeAccountSplitBackupAndPurgeLocalPassword(
            accountID: record.id,
            recipients: draft.recipients
        )

        let secured = try XCTUnwrap(vault.account(withID: record.id))
        XCTAssertEqual(secured.status, .splitSecured)
        XCTAssertNil(secured.tempPasswordSecretID)
        XCTAssertNil(try secrets.loadSecret(forKey: tempSecretID))
        XCTAssertEqual(vault.splitSecuredAccountsCount, 1)
        XCTAssertEqual(vault.residualPasswordsInSplitAccounts, 0)

        // 4. Rotating password preserves the SAME recordCode, increments revision, and purges again after send
        try vault.stageNewPasswordForAccount(id: record.id, newPassword: "NewBank@9988")
        let rotating = try XCTUnwrap(vault.account(withID: record.id))
        XCTAssertEqual(rotating.recordCode, record.recordCode)
        XCTAssertEqual(rotating.revision, 2)
        XCTAssertEqual(rotating.status, .pendingEmailPurge)
        let secondSecretID = try XCTUnwrap(rotating.tempPasswordSecretID)

        let secondDraft = try vault.makeAccountSplitMailDraft(for: record.id)
        XCTAssertTrue(secondDraft.body.contains("NewBank@9988"))
        XCTAssertFalse(secondDraft.body.contains("13812345678"))

        vault.completeAccountSplitBackupAndPurgeLocalPassword(
            accountID: record.id,
            recipients: secondDraft.recipients
        )
        XCTAssertNil(try secrets.loadSecret(forKey: secondSecretID))
        XCTAssertEqual(vault.residualPasswordsInSplitAccounts, 0)
    }

    func testBackwardCompatibleDecodingWithoutAccountsField() throws {
        let legacyJSON = """
        {
          "schemaVersion": 1,
          "devices": [],
          "preferences": {
            "primaryRecipientEmail": "328087666@qq.com",
            "secondaryRecipientEmail": "",
            "emailSubjectPrefix": "【锁屏密码】",
            "useBiometrics": true,
            "lockImmediatelyOnBackground": true,
            "autoClearClipboardSeconds": 90,
            "tonightReminderHour": 21,
            "tonightReminderMinute": 30,
            "hasDismissedHomeGuideBanner": false
          }
        }
        """
        let data = try XCTUnwrap(legacyJSON.data(using: .utf8))
        let decoded = try JSONDecoder().decode(VaultSnapshot.self, from: data)
        XCTAssertEqual(decoded.accounts, [])
        XCTAssertEqual(decoded.preferences.primaryRecipientEmail, "328087666@qq.com")
    }
}
