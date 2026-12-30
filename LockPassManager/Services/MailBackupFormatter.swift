import Foundation

public struct MailBackupDraft: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let deviceID: UUID
    public let entryID: UUID
    public let recipients: [String]
    public let subject: String
    public let body: String

    public init(
        id: UUID = UUID(),
        deviceID: UUID,
        entryID: UUID,
        recipients: [String],
        subject: String,
        body: String
    ) {
        self.id = id
        self.deviceID = deviceID
        self.entryID = entryID
        self.recipients = recipients
        self.subject = subject
        self.body = body
    }

    /// Plain text representation suitable for iOS Share Sheet or Clipboard fallback.
    public var shareableText: String {
        """
        \(subject)

        \(body)
        """
    }
}

public enum MailBackupFormatter {
    private static let subjectDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    private static let detailDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    /// Formats a searchable backup email containing STRICTLY the latest active passcode
    /// (never mixes in historical/old passcodes) for up to 2 recipient mailboxes.
    public static func makeDraft(
        device: ManagedDevice,
        entry: PasscodeEntry,
        latestPasscode: String,
        preferences: AppPreferences
    ) -> MailBackupDraft {
        let timestamp = entry.activatedAt ?? entry.createdAt
        let prefix = preferences.emailSubjectPrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrefix = prefix.isEmpty ? L10n.tr("mail.default_subject_prefix") : prefix
        let subject = "\(effectivePrefix)\(device.name) - \(subjectDateFormatter.string(from: timestamp))"

        let groupedPasscode = PasscodeDisplayFormatter.grouped(latestPasscode)
        let ownerSegment = device.ownerLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ""
            : L10n.tr("mail.owner_segment_fmt", device.ownerLabel)
        let trimmedNote = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)

        var lines: [String] = [
            L10n.tr("mail.lockscreen.device_line_fmt", device.name, ownerSegment),
            L10n.tr("mail.lockscreen.passcode_line_fmt", groupedPasscode),
            L10n.tr("mail.lockscreen.format_line_fmt", entry.format.shortName),
            L10n.tr("mail.lockscreen.revision_line_fmt", entry.revision),
            L10n.tr("mail.lockscreen.time_line_fmt", detailDateFormatter.string(from: timestamp))
        ]

        if !trimmedNote.isEmpty {
            lines.append(L10n.tr("mail.lockscreen.note_line_fmt", trimmedNote))
        }

        lines.append("")
        lines.append("——")
        lines.append(L10n.tr("mail.lockscreen.footer_find_fmt", device.name))
        lines.append(L10n.tr("mail.lockscreen.footer_note"))

        return MailBackupDraft(
            deviceID: device.id,
            entryID: entry.id,
            recipients: preferences.activeRecipientEmails,
            subject: subject,
            body: lines.joined(separator: "\n")
        )
    }

    /// Formats a Split-Storage backup email for an all-platform account record.
    /// SECURITY INVARIANT: This email contains ONLY `recordCode`, `platformName`, and `password`.
    /// It NEVER includes `accountIdentifier` (username/phone/email), so even if the mailbox is
    /// compromised, the attacker cannot know which account the password belongs to.
    public static func makeAccountSplitDraft(
        account: AccountRecord,
        password: String,
        preferences: AppPreferences,
        now: Date = Date()
    ) -> MailBackupDraft {
        let subject = L10n.tr(
            "mail.account.subject_fmt",
            account.recordCode,
            account.platformName,
            subjectDateFormatter.string(from: now)
        )

        let lines: [String] = [
            L10n.tr("mail.account.id_line_fmt", account.recordCode),
            L10n.tr("mail.account.platform_line_fmt", account.platformName),
            L10n.tr("mail.account.password_line_fmt", password),
            L10n.tr("mail.account.revision_line_fmt", account.revision),
            L10n.tr("mail.account.time_line_fmt", detailDateFormatter.string(from: now)),
            "",
            "——",
            L10n.tr("mail.account.footer_title"),
            L10n.tr("mail.account.footer_1"),
            L10n.tr("mail.account.footer_2"),
            L10n.tr("mail.account.footer_3_fmt", account.recordCode)
        ]

        return MailBackupDraft(
            deviceID: account.id,
            entryID: account.id,
            recipients: preferences.activeRecipientEmails,
            subject: subject,
            body: lines.joined(separator: "\n")
        )
    }
}
