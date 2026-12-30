import XCTest
@testable import LockPassManager

@MainActor
final class VaultRotationTests: XCTestCase {
    func testBlocksRotationUntilSystemMailAndRecipientAreBothBound() throws {
        // Case 1: Default Mail App NOT installed at all
        let vaultNotInstalled = VaultViewModel(
            storage: InMemoryVaultStorage(),
            secretStore: InMemorySecretStore(),
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: false, installed: false)
        )
        XCTAssertFalse(vaultNotInstalled.isDefaultMailAppInstalled)
        XCTAssertFalse(vaultNotInstalled.isSystemMailConfigured)
        XCTAssertFalse(vaultNotInstalled.isMailBackupReady)

        // Case 2: Default Mail App installed, but no email account logged in yet
        let vaultNoSystemMail = VaultViewModel(
            storage: InMemoryVaultStorage(),
            secretStore: InMemorySecretStore(),
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: false, installed: true)
        )
        var prefs1 = vaultNoSystemMail.preferences
        prefs1.primaryRecipientEmail = "328087666@qq.com"
        vaultNoSystemMail.savePreferences(prefs1)

        XCTAssertTrue(vaultNoSystemMail.isDefaultMailAppInstalled)
        XCTAssertFalse(vaultNoSystemMail.isSystemMailConfigured)
        XCTAssertTrue(vaultNoSystemMail.hasConfiguredRecipientEmail)
        XCTAssertFalse(vaultNoSystemMail.isMailBackupReady)

        let d1 = try vaultNoSystemMail.addDevice(
            name: "我的 iPhone",
            ownerLabel: "家长",
            kind: .iPhone,
            policy: PasscodePolicy(format: .sixDigitNumeric),
            reminderIntervalDays: 14,
            reminderHour: 21,
            reminderMinute: 30,
            initialPasscode: "318492"
        )
        XCTAssertThrowsError(try vaultNoSystemMail.stagePendingPasscode(for: d1.id, passcode: "849207", format: .sixDigitNumeric)) { error in
            XCTAssertEqual(error as? VaultError, .mailBackupNotReady)
        }

        // Case 2: System Mail configured, but recipient email NOT filled
        let vaultNoRecipient = VaultViewModel(
            storage: InMemoryVaultStorage(),
            secretStore: InMemorySecretStore(),
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: true)
        )
        XCTAssertTrue(vaultNoRecipient.isSystemMailConfigured)
        XCTAssertFalse(vaultNoRecipient.hasConfiguredRecipientEmail)
        XCTAssertFalse(vaultNoRecipient.isMailBackupReady)

        let d2 = try vaultNoRecipient.addDevice(
            name: "我的 iPad",
            ownerLabel: "家长",
            kind: .iPad,
            policy: PasscodePolicy(format: .sixDigitNumeric),
            reminderIntervalDays: 14,
            reminderHour: 21,
            reminderMinute: 30,
            initialPasscode: "318492"
        )
        XCTAssertThrowsError(try vaultNoRecipient.stagePendingPasscode(for: d2.id, passcode: "849207", format: .sixDigitNumeric)) { error in
            XCTAssertEqual(error as? VaultError, .mailBackupNotReady)
        }
    }

    func testThreeStepRotationPreservesOldPasscodeUntilConfirmed() throws {
        let storage = InMemoryVaultStorage()
        let secrets = InMemorySecretStore()
        let vault = VaultViewModel(
            storage: storage,
            secretStore: secrets,
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: true)
        )

        var prefs = vault.preferences
        prefs.primaryRecipientEmail = "dad@qq.com"
        prefs.secondaryRecipientEmail = "mom@163.com"
        vault.savePreferences(prefs)
        XCTAssertTrue(vault.isMailBackupReady)

        // Step 1: Add device with reminder policy and initial passcode
        let device = try vault.addDevice(
            name: "客厅 iPad",
            ownerLabel: "全家共用",
            kind: .iPad,
            policy: PasscodePolicy(format: .sixDigitNumeric),
            reminderIntervalDays: 14,
            reminderHour: 21,
            reminderMinute: 30,
            initialPasscode: "318492"
        )
        vault.markChildUsedDevice(id: device.id)
        XCTAssertNotNil(vault.device(withID: device.id)?.urgentRotationNote)

        // Step 2: Generate & stage new pending passcode -> old passcode MUST remain intact
        try vault.stagePendingPasscode(for: device.id, passcode: "849207", format: .sixDigitNumeric, note: "孩子写完作业后更新")
        let duringPending = try XCTUnwrap(vault.device(withID: device.id))
        XCTAssertEqual(vault.loadPasscode(for: duringPending.currentEntry), "318492")
        XCTAssertEqual(vault.loadPasscode(for: duringPending.pendingEntry), "849207")
        XCTAssertTrue(duringPending.history.isEmpty)

        // Step 3: Confirm updated in iOS Settings -> activates new, archives old, clears urgent flag, prepares email draft
        let draft = try vault.confirmPendingPasscodeApplied(for: device.id)
        let afterConfirm = try XCTUnwrap(vault.device(withID: device.id))

        XCTAssertNil(afterConfirm.pendingEntry)
        XCTAssertNil(afterConfirm.urgentRotationNote)
        XCTAssertEqual(vault.loadPasscode(for: afterConfirm.currentEntry), "849207")
        XCTAssertEqual(afterConfirm.history.count, 1)
        XCTAssertEqual(vault.loadPasscode(for: afterConfirm.history.first), "318492")

        // Verify email contains up to 2 recipients and STRICTLY only the latest passcode (never the old one)
        XCTAssertEqual(draft.recipients, ["dad@qq.com", "mom@163.com"])
        XCTAssertTrue(draft.subject.contains("客厅 iPad"))
        XCTAssertTrue(draft.body.contains("849 207"))
        XCTAssertFalse(draft.body.contains("318492"))
        XCTAssertFalse(draft.body.contains("318 492"))

        // Mark backed up
        vault.markEmailBackedUp(
            deviceID: device.id,
            entryID: draft.entryID,
            status: .sentViaSystemMail,
            recipients: draft.recipients
        )
        XCTAssertEqual(vault.device(withID: device.id)?.currentEntry?.emailStatus, .sentViaSystemMail)
    }

    func testCancelPendingRotationKeepsOldPasscodeUntouched() throws {
        let vault = VaultViewModel(
            storage: InMemoryVaultStorage(),
            secretStore: InMemorySecretStore(),
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: true)
        )
        var prefs = vault.preferences
        prefs.primaryRecipientEmail = "328087666@qq.com"
        vault.savePreferences(prefs)

        let device = try vault.addDevice(
            name: "爸爸的 iPhone",
            ownerLabel: "爸爸",
            kind: .iPhone,
            policy: PasscodePolicy(format: .sixDigitNumeric),
            reminderIntervalDays: 7,
            reminderHour: 21,
            reminderMinute: 0,
            initialPasscode: "507194"
        )

        try vault.stagePendingPasscode(for: device.id, passcode: "926381", format: .sixDigitNumeric)
        vault.cancelPendingPasscode(for: device.id)

        let updated = try XCTUnwrap(vault.device(withID: device.id))
        XCTAssertNil(updated.pendingEntry)
        XCTAssertEqual(vault.loadPasscode(for: updated.currentEntry), "507194")
        XCTAssertTrue(updated.history.isEmpty)
    }

    func testUnbindAndRebindICloudMailResetsAndRestoresReadiness() throws {
        let vault = VaultViewModel(
            storage: InMemoryVaultStorage(),
            secretStore: InMemorySecretStore(),
            reminderService: NoopReminderService(),
            mailChecker: MockSystemMailChecker(available: true)
        )
        var prefs = vault.preferences
        prefs.primaryRecipientEmail = "328087666@qq.com"
        vault.savePreferences(prefs)
        XCTAssertTrue(vault.isMailBackupReady)

        // Unbind returns to initial unbound state and clears recipient emails
        vault.unbindICloudMail()
        XCTAssertTrue(vault.preferences.isICloudMailManuallyUnbound)
        XCTAssertFalse(vault.isSystemMailConfigured)
        XCTAssertFalse(vault.hasConfiguredRecipientEmail)
        XCTAssertFalse(vault.isMailBackupReady)

        // Plain foreground refresh preserves unbound state until explicit re-check/rebind
        vault.refreshSystemMailAvailability()
        XCTAssertFalse(vault.isSystemMailConfigured)

        // Rebind re-detects iOS Mail availability and restores state once recipient is re-entered
        XCTAssertTrue(vault.rebindAndRefreshSystemMail())
        XCTAssertFalse(vault.preferences.isICloudMailManuallyUnbound)
        XCTAssertTrue(vault.isSystemMailConfigured)
        XCTAssertEqual(vault.missingMailPrimaryButtonTitle, L10n.tr("mail.missing_btn.recipient"))
        XCTAssertEqual(vault.missingMailShortButtonTitle, L10n.tr("mail.missing_short_btn.recipient"))

        var prefs2 = vault.preferences
        prefs2.primaryRecipientEmail = "328087666@qq.com"
        vault.savePreferences(prefs2)
        XCTAssertTrue(vault.isMailBackupReady)
    }
}
