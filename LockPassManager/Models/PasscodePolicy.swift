import Foundation

public enum PasscodeFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case sixDigitNumeric = "six_digit"
    case fourDigitNumeric = "four_digit"
    case customNumeric = "custom_numeric"
    case alphanumeric = "alphanumeric"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sixDigitNumeric: return L10n.tr("format.six_digit.full")
        case .fourDigitNumeric: return L10n.tr("format.four_digit.full")
        case .customNumeric: return L10n.tr("format.custom_numeric.full")
        case .alphanumeric: return L10n.tr("format.alphanumeric.full")
        }
    }

    public var shortName: String {
        switch self {
        case .sixDigitNumeric: return L10n.tr("format.six_digit.short")
        case .fourDigitNumeric: return L10n.tr("format.four_digit.short")
        case .customNumeric: return L10n.tr("format.custom_numeric.short")
        case .alphanumeric: return L10n.tr("format.alphanumeric.short")
        }
    }

    public var defaultLength: Int {
        switch self {
        case .sixDigitNumeric: return 6
        case .fourDigitNumeric: return 4
        case .customNumeric: return 8
        case .alphanumeric: return 8
        }
    }

    public var supportsCustomLength: Bool {
        switch self {
        case .sixDigitNumeric, .fourDigitNumeric: return false
        case .customNumeric, .alphanumeric: return true
        }
    }
}

public struct PasscodePolicy: Codable, Equatable, Sendable {
    public var format: PasscodeFormat
    public var customLength: Int
    public var avoidSequentialDigits: Bool
    public var avoidRepeatedDigits: Bool
    public var avoidRecentHistoryCount: Int

    public init(
        format: PasscodeFormat = .sixDigitNumeric,
        customLength: Int = 8,
        avoidSequentialDigits: Bool = true,
        avoidRepeatedDigits: Bool = true,
        avoidRecentHistoryCount: Int = 10
    ) {
        self.format = format
        self.customLength = min(max(customLength, 4), 16)
        self.avoidSequentialDigits = avoidSequentialDigits
        self.avoidRepeatedDigits = avoidRepeatedDigits
        self.avoidRecentHistoryCount = max(0, avoidRecentHistoryCount)
    }

    public var effectiveLength: Int {
        format.supportsCustomLength ? min(max(customLength, 4), 16) : format.defaultLength
    }
}

public enum PasscodeDisplayFormatter {
    /// Formats a passcode into visually easy-to-read groups (e.g., "849207" -> "849 207",
    /// "4829" -> "48 29", "83920147" -> "8392 0147") so parents can read and type it
    /// into iOS Settings without misreading digits.
    public static func grouped(_ passcode: String) -> String {
        let trimmed = passcode.trimmingCharacters(in: .whitespacesAndNewlines)
        let chars = Array(trimmed)
        let count = chars.count
        guard count >= 4 else { return trimmed }

        if count == 6 {
            return String(chars[0..<3]) + " " + String(chars[3..<6])
        }
        if count == 4 {
            return String(chars[0..<2]) + " " + String(chars[2..<4])
        }
        if count == 8 {
            return String(chars[0..<4]) + " " + String(chars[4..<8])
        }

        // For other lengths, group by 4 characters
        var groups: [String] = []
        var idx = 0
        while idx < count {
            let end = min(idx + 4, count)
            groups.append(String(chars[idx..<end]))
            idx = end
        }
        return groups.joined(separator: " ")
    }

    public static func masked(length: Int) -> String {
        let safeCount = max(4, min(length, 12))
        if safeCount == 6 {
            return "••• •••"
        }
        if safeCount == 4 {
            return "•• ••"
        }
        return String(repeating: "•", count: safeCount)
    }
}
