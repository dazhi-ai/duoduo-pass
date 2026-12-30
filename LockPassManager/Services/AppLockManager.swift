import CryptoKit
import Foundation
import LocalAuthentication
import Observation
import Security

public enum BiometryKind: Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    case none

    public var displayName: String {
        switch self {
        case .faceID: return L10n.tr("biometry.faceid")
        case .touchID: return L10n.tr("biometry.touchid")
        case .opticID: return L10n.tr("biometry.opticid")
        case .none: return L10n.tr("biometry.generic")
        }
    }

    public var sfSymbol: String {
        switch self {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        case .none: return "lock.shield"
        }
    }
}

public enum PinValidationResult: Equatable, Sendable {
    case success
    case incorrect(remainingBeforeCooldown: Int)
    case lockedOut(until: Date)
}

@MainActor
@Observable
public final class AppLockManager {
    private static let masterPinRecordKey = "master_pin_salted_hash_v1"
    private static let hashIterations = 100_000

    private let secretStore: SecretStoring

    public private(set) var hasMasterPin: Bool = false
    public private(set) var isUnlocked: Bool = false
    public private(set) var isAuthenticatingBiometrics: Bool = false
    public private(set) var failedAttempts: Int = 0
    public private(set) var lockoutUntil: Date?
    public private(set) var lastErrorMessage: String?

    public init(secretStore: SecretStoring = KeychainStore()) {
        self.secretStore = secretStore
        self.hasMasterPin = (try? secretStore.loadSecret(forKey: Self.masterPinRecordKey)) != nil
        self.isUnlocked = false
    }

    public var availableBiometry: BiometryKind {
        let context = LAContext()
        var error: NSError?
        // Strictly check biometrics-only policy so it NEVER falls back to the iOS device lockscreen passcode!
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .none
        }
    }

    public func isLockedOut(now: Date = Date()) -> Bool {
        guard let lockoutUntil else { return false }
        return now < lockoutUntil
    }

    public func remainingLockoutSeconds(now: Date = Date()) -> Int {
        guard let lockoutUntil else { return 0 }
        return max(0, Int(ceil(lockoutUntil.timeIntervalSince(now))))
    }

    public func setMasterPin(_ pin: String) throws {
        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 6, trimmed.allSatisfy(\.isNumber) else {
            throw NSError(
                domain: "LockPassManager.AppLock",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("lock.error.pin_length")]
            )
        }
        let encoded = Self.makeSaltedHashRecord(for: trimmed)
        try secretStore.saveSecret(encoded, forKey: Self.masterPinRecordKey)
        hasMasterPin = true
        isUnlocked = true
        failedAttempts = 0
        lockoutUntil = nil
        lastErrorMessage = nil
    }

    public func verifyMasterPin(_ pin: String, now: Date = Date()) -> PinValidationResult {
        if let until = lockoutUntil, now < until {
            return .lockedOut(until: until)
        }
        if let until = lockoutUntil, now >= until {
            lockoutUntil = nil
        }

        guard let storedRecord = try? secretStore.loadSecret(forKey: Self.masterPinRecordKey) else {
            return .incorrect(remainingBeforeCooldown: 5)
        }

        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        if Self.verify(pin: trimmed, against: storedRecord) {
            failedAttempts = 0
            lockoutUntil = nil
            lastErrorMessage = nil
            isUnlocked = true
            return .success
        }

        failedAttempts += 1
        if failedAttempts >= 5 {
            let cooldownSeconds: TimeInterval
            switch failedAttempts {
            case 5: cooldownSeconds = 30
            case 6: cooldownSeconds = 60
            case 7: cooldownSeconds = 180
            default: cooldownSeconds = 300
            }
            let until = now.addingTimeInterval(cooldownSeconds)
            lockoutUntil = until
            lastErrorMessage = L10n.tr("lock.error.cooldown_fmt", Int(cooldownSeconds))
            return .lockedOut(until: until)
        }

        let remaining = max(0, 5 - failedAttempts)
        lastErrorMessage = L10n.tr("lock.error.wrong_remaining_fmt", remaining)
        return .incorrect(remainingBeforeCooldown: remaining)
    }

    public func changeMasterPin(currentPin: String, newPin: String) throws -> Bool {
        guard let storedRecord = try? secretStore.loadSecret(forKey: Self.masterPinRecordKey),
              Self.verify(pin: currentPin.trimmingCharacters(in: .whitespacesAndNewlines), against: storedRecord) else {
            return false
        }
        try setMasterPin(newPin)
        return true
    }

    public func lock() {
        guard hasMasterPin else { return }
        isUnlocked = false
    }

    public func authenticateWithBiometrics() async -> Bool {
        guard hasMasterPin, !isLockedOut() else { return false }
        let context = LAContext()
        // Explicitly hide system fallback button ("Enter Passcode") so child cannot use device lockscreen passcode
        context.localizedFallbackTitle = ""
        context.localizedCancelTitle = L10n.tr("lock.biometry.cancel")

        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            lastErrorMessage = L10n.tr("lock.biometry.unavailable_fmt", availableBiometry.displayName)
            return false
        }

        isAuthenticatingBiometrics = true
        defer { isAuthenticatingBiometrics = false }

        do {
            let succeeded = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: L10n.tr("lock.biometry.reason")
            )
            if succeeded {
                isUnlocked = true
                failedAttempts = 0
                lockoutUntil = nil
                lastErrorMessage = nil
            }
            return succeeded
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .appCancel, .systemCancel, .userFallback:
                lastErrorMessage = nil
            case .biometryLockout:
                lastErrorMessage = L10n.tr("lock.biometry.locked_fmt", availableBiometry.displayName)
            default:
                lastErrorMessage = L10n.tr("lock.biometry.failed")
            }
            return false
        } catch {
            lastErrorMessage = L10n.tr("lock.biometry.failed")
            return false
        }
    }

    // MARK: - Cryptographic Salted Iterated Hash

    private static func makeSaltedHashRecord(for pin: String) -> String {
        var saltBytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        let saltData = Data(saltBytes)
        let derived = deriveDigest(pin: pin, salt: saltData, iterations: hashIterations)
        return "v1:\(hashIterations):\(saltData.base64EncodedString()):\(derived.base64EncodedString())"
    }

    private static func verify(pin: String, against record: String) -> Bool {
        let parts = record.split(separator: ":")
        guard parts.count == 4,
              parts[0] == "v1",
              let iterations = Int(parts[1]),
              iterations >= 1_000,
              let saltData = Data(base64Encoded: String(parts[2])),
              let expectedDigest = Data(base64Encoded: String(parts[3])) else {
            return false
        }
        let actualDigest = deriveDigest(pin: pin, salt: saltData, iterations: iterations)
        return constantTimeEqual(actualDigest, expectedDigest)
    }

    private static func deriveDigest(pin: String, salt: Data, iterations: Int) -> Data {
        let pinData = Data(pin.utf8)
        var current = Data(SHA256.hash(data: salt + pinData))
        for _ in 1..<iterations {
            var hasher = SHA256()
            hasher.update(data: current)
            hasher.update(data: salt)
            current = Data(hasher.finalize())
        }
        return current
    }

    private static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var diff: UInt8 = 0
        for (a, b) in zip(lhs, rhs) {
            diff |= (a ^ b)
        }
        return diff == 0
    }
}
