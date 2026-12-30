import Foundation

public enum DeviceKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case iPhone
    case iPad
    case backupPhone
    case other

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .iPhone: return L10n.tr("device.kind.iphone")
        case .iPad: return L10n.tr("device.kind.ipad")
        case .backupPhone: return L10n.tr("device.kind.backup_phone")
        case .other: return L10n.tr("device.kind.other")
        }
    }

    public var sfSymbol: String {
        switch self {
        case .iPhone: return "iphone"
        case .iPad: return "ipad"
        case .backupPhone: return "iphone.gen2"
        case .other: return "lock.shield"
        }
    }
}

public enum EmailDeliveryStatus: String, Codable, Sendable {
    case notSent
    case sentViaSystemMail
    case sharedManually

    public var displayText: String {
        switch self {
        case .notSent: return L10n.tr("email_status.not_sent")
        case .sentViaSystemMail: return L10n.tr("email_status.sent_mail")
        case .sharedManually: return L10n.tr("email_status.shared")
        }
    }

    public var shortBadge: String {
        switch self {
        case .notSent: return L10n.tr("email_status.badge.not_sent")
        case .sentViaSystemMail: return L10n.tr("email_status.badge.sent_mail")
        case .sharedManually: return L10n.tr("email_status.badge.shared")
        }
    }

    public var isBackedUp: Bool {
        self != .notSent
    }
}

/// Non-secret metadata for a passcode revision.
/// The plaintext passcode is NEVER written to disk JSON; it lives exclusively in Keychain under `secretID`.
public struct PasscodeEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var secretID: String
    public var revision: Int
    public var format: PasscodeFormat
    public var length: Int
    public var createdAt: Date
    public var activatedAt: Date?
    public var note: String
    public var emailStatus: EmailDeliveryStatus
    public var emailSentAt: Date?
    public var emailRecipients: [String]

    public init(
        id: UUID = UUID(),
        secretID: String = UUID().uuidString,
        revision: Int,
        format: PasscodeFormat,
        length: Int = 6,
        createdAt: Date = Date(),
        activatedAt: Date? = nil,
        note: String = "",
        emailStatus: EmailDeliveryStatus = .notSent,
        emailSentAt: Date? = nil,
        emailRecipients: [String] = []
    ) {
        self.id = id
        self.secretID = secretID
        self.revision = revision
        self.format = format
        self.length = length
        self.createdAt = createdAt
        self.activatedAt = activatedAt
        self.note = note
        self.emailStatus = emailStatus
        self.emailSentAt = emailSentAt
        self.emailRecipients = emailRecipients
    }
}

public struct ManagedDevice: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var ownerLabel: String
    public var kind: DeviceKind
    public var policy: PasscodePolicy
    public var reminderIntervalDays: Int // 0 = disabled
    public var reminderHour: Int
    public var reminderMinute: Int
    public var currentEntry: PasscodeEntry?
    public var pendingEntry: PasscodeEntry?
    public var history: [PasscodeEntry]
    public var urgentRotationNote: String?
    public var urgentReminderDate: Date?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        ownerLabel: String = L10n.tr("device.default_owner"),
        kind: DeviceKind = .iPhone,
        policy: PasscodePolicy = PasscodePolicy(),
        reminderIntervalDays: Int = 14,
        reminderHour: Int = 21,
        reminderMinute: Int = 30,
        currentEntry: PasscodeEntry? = nil,
        pendingEntry: PasscodeEntry? = nil,
        history: [PasscodeEntry] = [],
        urgentRotationNote: String? = nil,
        urgentReminderDate: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.ownerLabel = ownerLabel
        self.kind = kind
        self.policy = policy
        self.reminderIntervalDays = reminderIntervalDays
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.currentEntry = currentEntry
        self.pendingEntry = pendingEntry
        self.history = history
        self.urgentRotationNote = urgentRotationNote
        self.urgentReminderDate = urgentReminderDate
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var nextRevisionNumber: Int {
        let maxHistory = history.map(\.revision).max() ?? 0
        let currentRev = currentEntry?.revision ?? 0
        let pendingRev = pendingEntry?.revision ?? 0
        return max(maxHistory, currentRev, pendingRev) + 1
    }

    public var lastChangedAt: Date? {
        currentEntry?.activatedAt ?? currentEntry?.createdAt
    }

    public var nextScheduledRotationDate: Date? {
        guard reminderIntervalDays > 0, let baseDate = lastChangedAt else { return nil }
        guard let targetDay = Calendar.current.date(byAdding: .day, value: reminderIntervalDays, to: baseDate) else {
            return nil
        }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: targetDay)
        comps.hour = reminderHour
        comps.minute = reminderMinute
        return Calendar.current.date(from: comps) ?? targetDay
    }

    public func daysSinceLastChange(now: Date = Date()) -> Int? {
        guard let baseDate = lastChangedAt else { return nil }
        return max(0, Calendar.current.dateComponents([.day], from: baseDate, to: now).day ?? 0)
    }

    public func isRotationDue(now: Date = Date()) -> Bool {
        if urgentRotationNote != nil {
            return true
        }
        guard let nextDate = nextScheduledRotationDate else { return false }
        return now >= nextDate
    }

    public var needsEmailBackup: Bool {
        guard let current = currentEntry else { return false }
        return !current.emailStatus.isBackedUp
    }

    public var reminderSummary: String {
        guard reminderIntervalDays > 0 else { return L10n.tr("device.reminder_off") }
        let timeText = String(format: "%02d:%02d", reminderHour, reminderMinute)
        return L10n.tr("device.reminder_summary_fmt", reminderIntervalDays, timeText)
    }

    public var allSecretIDs: [String] {
        var ids: [String] = []
        if let current = currentEntry?.secretID { ids.append(current) }
        if let pending = pendingEntry?.secretID { ids.append(pending) }
        ids.append(contentsOf: history.map(\.secretID))
        return ids
    }
}
