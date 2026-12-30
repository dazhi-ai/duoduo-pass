import XCTest
@testable import LockPassManager

final class MailBackupFormatterTests: XCTestCase {
    func testActiveRecipientsDeduplicatesAndCapsAtTwo() {
        var prefs = AppPreferences(
            primaryRecipientEmail: " Dad@qq.com ",
            secondaryRecipientEmail: "dad@qq.com"
        )
        XCTAssertEqual(prefs.activeRecipientEmails, ["Dad@qq.com"])

        prefs.secondaryRecipientEmail = "mom@163.com"
        XCTAssertEqual(prefs.activeRecipientEmails, ["Dad@qq.com", "mom@163.com"])

        XCTAssertTrue(AppPreferences.isValidEmailFormat("parent@qq.com"))
        XCTAssertFalse(AppPreferences.isValidEmailFormat("invalid-email"))
        XCTAssertFalse(AppPreferences.isValidEmailFormat("a@b"))
    }

    func testFormattedMailContainsOnlyLatestPasscode() {
        let device = ManagedDevice(name: "学习 iPad", ownerLabel: "全家共用", kind: .iPad)
        let entry = PasscodeEntry(
            revision: 3,
            format: .sixDigitNumeric,
            length: 6,
            createdAt: Date(),
            activatedAt: Date(),
            note: "周末更新"
        )
        let prefs = AppPreferences(primaryRecipientEmail: "parent@qq.com")
        let draft = MailBackupFormatter.makeDraft(
            device: device,
            entry: entry,
            latestPasscode: "739154",
            preferences: prefs
        )

        XCTAssertEqual(draft.recipients, ["parent@qq.com"])
        XCTAssertTrue(draft.subject.hasPrefix("\(L10n.tr("mail.default_subject_prefix"))学习 iPad - "))
        XCTAssertTrue(draft.body.contains("739 154"))
        XCTAssertTrue(draft.body.contains(L10n.tr("mail.lockscreen.revision_line_fmt", 3)))
        XCTAssertTrue(draft.body.contains("周末更新"))
        XCTAssertTrue(draft.body.contains(L10n.tr("mail.lockscreen.footer_note")))
    }
}
