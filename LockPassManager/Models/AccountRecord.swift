import Foundation
import Security

public enum AccountSplitStatus: String, Codable, Sendable {
    /// Newly added or updating password; password is temporarily held in Keychain
    /// until the user sends the backup email, at which point it is purged locally.
    case pendingEmailPurge
    /// Backup email has been sent and the local password has been permanently deleted from Keychain.
    case splitSecured

    public var badgeTitle: String {
        switch self {
        case .pendingEmailPurge: return L10n.tr("account.status.pending")
        case .splitSecured: return L10n.tr("account.status.secured")
        }
    }
}

/// Represents an all-platform account record using Split-Storage security:
/// - Locally stores: unique `recordCode` (e.g. "PW-8K4M9P"), `platformName`, `accountIdentifier` (shown masked by default).
/// - Password is ONLY held temporarily in Keychain under `tempPasswordSecretID` before emailing,
///   and is **permanently deleted** from Keychain the moment the backup email is sent!
public struct AccountRecord: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var recordCode: String
    public var platformName: String
    public var accountIdentifier: String
    public var note: String
    public var revision: Int
    public var status: AccountSplitStatus
    /// Non-nil ONLY while `status == .pendingEmailPurge`. Always cleared to `nil` after email send & Keychain purge.
    public var tempPasswordSecretID: String?
    public var createdAt: Date
    public var lastEmailSentAt: Date?
    public var lastEmailRecipients: [String]
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        recordCode: String,
        platformName: String,
        accountIdentifier: String,
        note: String = "",
        revision: Int = 1,
        status: AccountSplitStatus = .pendingEmailPurge,
        tempPasswordSecretID: String? = UUID().uuidString,
        createdAt: Date = Date(),
        lastEmailSentAt: Date? = nil,
        lastEmailRecipients: [String] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.recordCode = recordCode
        self.platformName = platformName
        self.accountIdentifier = accountIdentifier
        self.note = note
        self.revision = revision
        self.status = status
        self.tempPasswordSecretID = tempPasswordSecretID
        self.createdAt = createdAt
        self.lastEmailSentAt = lastEmailSentAt
        self.lastEmailRecipients = lastEmailRecipients
        self.updatedAt = updatedAt
    }

    public var maskedAccount: String {
        AccountIdentifierMasker.mask(accountIdentifier)
    }
}

public enum AccountRecordCodeGenerator {
    // Unambiguous uppercase alphanumeric characters (excludes 0, O, 1, I, L)
    private static let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

    public static func generateUniqueCode(existingCodes: Set<String>) -> String {
        for _ in 0..<200 {
            let suffix = randomChars(length: 6)
            let code = "PW-\(suffix)"
            if !existingCodes.contains(code) {
                return code
            }
        }
        return "PW-\(UUID().uuidString.prefix(8).uppercased())"
    }

    private static func randomChars(length: Int) -> String {
        var out = ""
        out.reserveCapacity(length)
        let bound = UInt32(alphabet.count)
        let limit = UInt32.max - (UInt32.max % bound)
        for _ in 0..<length {
            var val: UInt32 = 0
            repeat {
                _ = SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt32>.size, &val)
            } while val >= limit
            out.append(alphabet[Int(val % bound)])
        }
        return out
    }
}

public enum AccountIdentifierMasker {
    /// Masks phone numbers, email addresses, and generic usernames by default
    /// so casual shoulder-surfing or app inspection hides the full login account.
    public static func mask(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return L10n.tr("account.unfilled") }

        // 1. Email format: "328087666@qq.com" -> "328***@qq.com"
        if let atIndex = trimmed.firstIndex(of: "@") {
            let localPart = String(trimmed[..<atIndex])
            let domainPart = String(trimmed[atIndex...])
            if localPart.count <= 2 {
                return String(localPart.prefix(1)) + "***" + domainPart
            }
            if localPart.count <= 4 {
                return String(localPart.prefix(2)) + "***" + domainPart
            }
            return String(localPart.prefix(3)) + "***" + domainPart
        }

        // 2. Mobile phone / pure numeric >= 7 digits: "13812345678" -> "138****5678"
        if trimmed.allSatisfy(\.isNumber), trimmed.count >= 7 {
            let prefix = String(trimmed.prefix(3))
            let suffix = String(trimmed.suffix(4))
            return "\(prefix)****\(suffix)"
        }

        // 3. Generic username
        let chars = Array(trimmed)
        switch chars.count {
        case 1:
            return "*"
        case 2:
            return "\(chars[0])*"
        case 3...4:
            return "\(chars[0])***\(chars[chars.count - 1])"
        default:
            return "\(String(chars.prefix(2)))***\(String(chars.suffix(2)))"
        }
    }
}
