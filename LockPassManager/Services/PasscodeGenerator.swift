import Foundation
import Security

public enum PasscodeGenerationError: LocalizedError, Equatable {
    case unableToSatisfyPolicy

    public var errorDescription: String? {
        L10n.tr("gen.error.unable")
    }
}

public struct PasscodeStrength: Equatable, Sendable {
    public let score: Int // 1...4
    public let label: String
}

public struct PasscodeGenerator: Sendable {
    private static let digitsPool = Array("0123456789")
    // Exclude visually ambiguous characters (0, O, 1, l, I) for easier manual typing on lock screens
    private static let lettersPool = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz")
    private static let uppercasePool = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
    private static let lowercasePool = Array("abcdefghijkmnopqrstuvwxyz")
    private static let symbolsPool = Array("!@#$%^&*?-_")
    private static let alphanumericPool = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789")

    public init() {}

    /// Generates a strong random account password with configurable length and optional symbols,
    /// guaranteeing at least one uppercase letter, lowercase letter, digit (and symbol if enabled).
    public func generateAccountPassword(length: Int = 12, includeSymbols: Bool = true) -> String {
        let clampedLength = max(8, min(length, 24))
        var pool = Self.alphanumericPool
        var required: [Character] = [
            Self.uppercasePool[secureRandomIndex(upperBound: Self.uppercasePool.count)],
            Self.lowercasePool[secureRandomIndex(upperBound: Self.lowercasePool.count)],
            Self.digitsPool[secureRandomIndex(upperBound: Self.digitsPool.count)]
        ]
        if includeSymbols {
            pool += Self.symbolsPool
            required.append(Self.symbolsPool[secureRandomIndex(upperBound: Self.symbolsPool.count)])
        }

        var chars = required
        while chars.count < clampedLength {
            chars.append(pool[secureRandomIndex(upperBound: pool.count)])
        }
        // Fisher-Yates shuffle using secure randomness
        for i in stride(from: chars.count - 1, through: 1, by: -1) {
            let j = secureRandomIndex(upperBound: i + 1)
            chars.swapAt(i, j)
        }
        return String(chars)
    }

    public func generate(
        policy: PasscodePolicy,
        recentPasscodes: [String] = []
    ) throws -> String {
        let excludedSet = Set(recentPasscodes.prefix(policy.avoidRecentHistoryCount))
        let length = policy.effectiveLength

        for _ in 0..<500 {
            let candidate: String
            switch policy.format {
            case .sixDigitNumeric, .fourDigitNumeric, .customNumeric:
                candidate = randomString(from: Self.digitsPool, length: length)
            case .alphanumeric:
                candidate = randomAlphanumeric(length: length)
            }

            if isAcceptable(candidate, policy: policy, excluded: excludedSet) {
                return candidate
            }
        }

        throw PasscodeGenerationError.unableToSatisfyPolicy
    }

    public func evaluateStrength(of passcode: String) -> PasscodeStrength {
        let trimmed = passcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return PasscodeStrength(score: 1, label: L10n.tr("strength.empty"))
        }
        let chars = Array(trimmed)
        let uniqueCount = Set(chars).count
        var score = 0

        if chars.count >= 6 { score += 1 }
        if chars.count >= 8 { score += 1 }
        if uniqueCount >= max(3, chars.count / 2 + 1) { score += 1 }
        if !hasLongSequence(trimmed) && !hasTripleRepeat(trimmed) { score += 1 }
        if trimmed.rangeOfCharacter(from: .letters) != nil &&
            trimmed.rangeOfCharacter(from: .decimalDigits) != nil {
            score += 1
        }

        switch score {
        case 0...1: return PasscodeStrength(score: 1, label: L10n.tr("strength.weak"))
        case 2: return PasscodeStrength(score: 2, label: L10n.tr("strength.medium"))
        case 3: return PasscodeStrength(score: 3, label: L10n.tr("strength.good"))
        default: return PasscodeStrength(score: 4, label: L10n.tr("strength.strong"))
        }
    }

    public func isAcceptable(
        _ candidate: String,
        policy: PasscodePolicy,
        excluded: Set<String>
    ) -> Bool {
        guard !excluded.contains(candidate) else { return false }

        let chars = Array(candidate)
        guard chars.count == policy.effectiveLength else { return false }

        if policy.avoidRepeatedDigits {
            if Set(chars).count <= 2 && chars.count >= 4 {
                return false
            }
            if hasTripleRepeat(candidate) {
                return false
            }
        }

        if policy.avoidSequentialDigits && hasLongSequence(candidate) {
            return false
        }

        // Reject common year patterns
        if policy.format == .fourDigitNumeric, let number = Int(candidate), (1950...2035).contains(number) {
            return false
        }
        if policy.format == .sixDigitNumeric {
            let prefix4 = String(candidate.prefix(4))
            if let year = Int(prefix4), (1980...2035).contains(year) {
                return false
            }
            // Reject ABCABC or ABABAB
            if String(chars[0..<3]) == String(chars[3..<6]) {
                return false
            }
            if chars[0] == chars[2] && chars[2] == chars[4] &&
                chars[1] == chars[3] && chars[3] == chars[5] {
                return false
            }
            // Reject palindromes like 149941
            if chars == chars.reversed() {
                return false
            }
        }

        return true
    }

    private func hasTripleRepeat(_ text: String) -> Bool {
        let chars = Array(text)
        guard chars.count >= 3 else { return false }
        for idx in 0...(chars.count - 3) {
            if chars[idx] == chars[idx + 1] && chars[idx + 1] == chars[idx + 2] {
                return true
            }
        }
        return false
    }

    private func hasLongSequence(_ text: String) -> Bool {
        let scalars = text.unicodeScalars.map(\.value)
        guard scalars.count >= 3 else { return false }
        for idx in 0...(scalars.count - 3) {
            let a = Int(scalars[idx])
            let b = Int(scalars[idx + 1])
            let c = Int(scalars[idx + 2])
            if (b - a == 1 && c - b == 1) || (b - a == -1 && c - b == -1) {
                return true
            }
        }
        return false
    }

    private func randomAlphanumeric(length: Int) -> String {
        var chars = Array(randomString(from: Self.alphanumericPool, length: length))
        let raw = String(chars)
        if raw.rangeOfCharacter(from: .decimalDigits) == nil ||
            raw.rangeOfCharacter(from: .letters) == nil {
            if chars.count >= 2 {
                chars[0] = Self.lettersPool[secureRandomIndex(upperBound: Self.lettersPool.count)]
                chars[1] = Self.digitsPool[secureRandomIndex(upperBound: Self.digitsPool.count)]
                chars.shuffle()
            }
        }
        return String(chars)
    }

    private func randomString(from pool: [Character], length: Int) -> String {
        var output = String()
        output.reserveCapacity(length)
        for _ in 0..<length {
            output.append(pool[secureRandomIndex(upperBound: pool.count)])
        }
        return output
    }

    private func secureRandomIndex(upperBound: Int) -> Int {
        precondition(upperBound > 0)
        let bound = UInt32(upperBound)
        let limit = UInt32.max - (UInt32.max % bound)
        var randomValue: UInt32 = 0
        repeat {
            let status = SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt32>.size, &randomValue)
            if status != errSecSuccess {
                return Int.random(in: 0..<upperBound)
            }
        } while randomValue >= limit
        return Int(randomValue % bound)
    }
}
