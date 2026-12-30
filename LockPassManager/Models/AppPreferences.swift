import Foundation

public struct AppPreferences: Codable, Equatable, Sendable {
    /// Primary recipient email (required for auto-filling Mail).
    public var primaryRecipientEmail: String
    /// Optional second recipient email (e.g., spouse's mailbox). Max 2 total.
    public var secondaryRecipientEmail: String
    public var emailSubjectPrefix: String
    public var useBiometrics: Bool
    public var lockImmediatelyOnBackground: Bool
    public var autoClearClipboardSeconds: Int
    public var tonightReminderHour: Int
    public var tonightReminderMinute: Int
    public var hasDismissedHomeGuideBanner: Bool
    /// Allows the user to explicitly unbind iCloud Mail inside the app to return
    /// to the initial unbound state for re-testing the complete onboarding & gating flow.
    public var isICloudMailManuallyUnbound: Bool

    public init(
        primaryRecipientEmail: String = "",
        secondaryRecipientEmail: String = "",
        emailSubjectPrefix: String = "",
        useBiometrics: Bool = true,
        lockImmediatelyOnBackground: Bool = true,
        autoClearClipboardSeconds: Int = 90,
        tonightReminderHour: Int = 21,
        tonightReminderMinute: Int = 30,
        hasDismissedHomeGuideBanner: Bool = false,
        isICloudMailManuallyUnbound: Bool = false
    ) {
        self.primaryRecipientEmail = primaryRecipientEmail
        self.secondaryRecipientEmail = secondaryRecipientEmail
        self.emailSubjectPrefix = emailSubjectPrefix
        self.useBiometrics = useBiometrics
        self.lockImmediatelyOnBackground = lockImmediatelyOnBackground
        self.autoClearClipboardSeconds = autoClearClipboardSeconds
        self.tonightReminderHour = tonightReminderHour
        self.tonightReminderMinute = tonightReminderMinute
        self.hasDismissedHomeGuideBanner = hasDismissedHomeGuideBanner
        self.isICloudMailManuallyUnbound = isICloudMailManuallyUnbound
    }

    private enum CodingKeys: String, CodingKey {
        case primaryRecipientEmail
        case secondaryRecipientEmail
        case emailSubjectPrefix
        case useBiometrics
        case lockImmediatelyOnBackground
        case autoClearClipboardSeconds
        case tonightReminderHour
        case tonightReminderMinute
        case hasDismissedHomeGuideBanner
        case isICloudMailManuallyUnbound
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.primaryRecipientEmail = try c.decodeIfPresent(String.self, forKey: .primaryRecipientEmail) ?? ""
        self.secondaryRecipientEmail = try c.decodeIfPresent(String.self, forKey: .secondaryRecipientEmail) ?? ""
        self.emailSubjectPrefix = try c.decodeIfPresent(String.self, forKey: .emailSubjectPrefix) ?? ""
        self.useBiometrics = try c.decodeIfPresent(Bool.self, forKey: .useBiometrics) ?? true
        self.lockImmediatelyOnBackground = try c.decodeIfPresent(Bool.self, forKey: .lockImmediatelyOnBackground) ?? true
        self.autoClearClipboardSeconds = try c.decodeIfPresent(Int.self, forKey: .autoClearClipboardSeconds) ?? 90
        self.tonightReminderHour = try c.decodeIfPresent(Int.self, forKey: .tonightReminderHour) ?? 21
        self.tonightReminderMinute = try c.decodeIfPresent(Int.self, forKey: .tonightReminderMinute) ?? 30
        self.hasDismissedHomeGuideBanner = try c.decodeIfPresent(Bool.self, forKey: .hasDismissedHomeGuideBanner) ?? false
        self.isICloudMailManuallyUnbound = try c.decodeIfPresent(Bool.self, forKey: .isICloudMailManuallyUnbound) ?? false
    }

    /// Returns up to 2 deduplicated, trimmed, non-empty recipient email addresses.
    public var activeRecipientEmails: [String] {
        var result: [String] = []
        let candidates = [primaryRecipientEmail, secondaryRecipientEmail]
        for raw in candidates {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !result.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                result.append(trimmed)
            }
        }
        return Array(result.prefix(2))
    }

    public static func isValidEmailFormat(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return false }
        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains(".") else { return false }
        let domainParts = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domainParts.count >= 2 && domainParts.allSatisfy { !$0.isEmpty }
    }
}

public struct VaultSnapshot: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var devices: [ManagedDevice]
    public var accounts: [AccountRecord]
    public var preferences: AppPreferences

    public init(
        schemaVersion: Int = 2,
        devices: [ManagedDevice] = [],
        accounts: [AccountRecord] = [],
        preferences: AppPreferences = AppPreferences()
    ) {
        self.schemaVersion = schemaVersion
        self.devices = devices
        self.accounts = accounts
        self.preferences = preferences
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case devices
        case accounts
        case preferences
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.devices = try container.decodeIfPresent([ManagedDevice].self, forKey: .devices) ?? []
        self.accounts = try container.decodeIfPresent([AccountRecord].self, forKey: .accounts) ?? []
        self.preferences = try container.decodeIfPresent(AppPreferences.self, forKey: .preferences) ?? AppPreferences()
    }
}
