import Foundation
import MessageUI
import Observation
#if canImport(UIKit)
import UIKit
#endif

public protocol SystemMailChecking: Sendable {
    @MainActor func isDefaultMailAppInstalled() -> Bool
    @MainActor func canSendSystemMail() -> Bool
}

public struct AppleSystemMailChecker: SystemMailChecking {
    public init() {}

    @MainActor public func isDefaultMailAppInstalled() -> Bool {
        if MFMailComposeViewController.canSendMail() {
            return true
        }
        #if canImport(UIKit)
        if let url = URL(string: "message://") {
            return UIApplication.shared.canOpenURL(url)
        }
        #endif
        return false
    }

    @MainActor public func canSendSystemMail() -> Bool {
        MFMailComposeViewController.canSendMail()
    }
}

public struct MockSystemMailChecker: SystemMailChecking {
    public let installed: Bool
    public let available: Bool

    public init(available: Bool, installed: Bool? = nil) {
        self.available = available
        self.installed = installed ?? available
    }

    @MainActor public func isDefaultMailAppInstalled() -> Bool { installed }
    @MainActor public func canSendSystemMail() -> Bool { available }
}

public enum iCloudMailSettingsLauncher {
    public static let appStoreNativeURL = URL(string: "itms-apps://apps.apple.com/app/id1108187098")!
    public static let appStoreWebURL = URL(string: "https://apps.apple.com/app/id1108187098")!

    /// Opens the iOS Settings app via Apple's official public API (`UIApplication.openSettingsURLString`),
    /// fully compliant with App Store Review guidelines, where the user follows the 4-step iCloud Mail guide.
    @MainActor
    public static func openiOSSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #endif
    }

    /// Quiet recovery link in case the user previously uninstalled Apple's built-in Mail component.
    @MainActor
    public static func openAppStoreMailRecovery() {
        #if canImport(UIKit)
        UIApplication.shared.open(appStoreNativeURL) { opened in
            if !opened {
                UIApplication.shared.open(appStoreWebURL)
            }
        }
        #endif
    }
}

public enum VaultError: LocalizedError, Equatable {
    case deviceNotFound
    case noPendingPasscode
    case invalidPasscode(String)
    case secretMissing
    case mailBackupNotReady

    public var errorDescription: String? {
        switch self {
        case .deviceNotFound:
            return L10n.tr("vault.error.device_not_found")
        case .noPendingPasscode:
            return L10n.tr("vault.error.no_pending")
        case .invalidPasscode(let reason):
            return reason
        case .secretMissing:
            return L10n.tr("vault.error.secret_missing")
        case .mailBackupNotReady:
            return L10n.tr("vault.error.mail_not_ready")
        }
    }
}

@MainActor
@Observable
public final class VaultViewModel {
    private let storage: VaultPersisting
    private let secretStore: SecretStoring
    private let generator: PasscodeGenerator
    private let reminderService: ReminderScheduling
    private let mailChecker: SystemMailChecking

    public private(set) var devices: [ManagedDevice] = []
    public private(set) var accounts: [AccountRecord] = []
    public var preferences: AppPreferences = AppPreferences()
    public private(set) var isDefaultMailAppInstalled: Bool = false
    public private(set) var isSystemMailConfigured: Bool = false
    public var errorMessage: String?
    public var toastMessage: String?

    public init(
        storage: VaultPersisting = LocalVaultStorage(),
        secretStore: SecretStoring = KeychainStore(),
        generator: PasscodeGenerator = PasscodeGenerator(),
        reminderService: ReminderScheduling = LocalReminderService(),
        mailChecker: SystemMailChecking = AppleSystemMailChecker()
    ) {
        self.storage = storage
        self.secretStore = secretStore
        self.generator = generator
        self.reminderService = reminderService
        self.mailChecker = mailChecker
        load()
        refreshSystemMailAvailability()
    }

    public func refreshSystemMailAvailability() {
        let osCanSend = mailChecker.canSendSystemMail()
        isDefaultMailAppInstalled = osCanSend || mailChecker.isDefaultMailAppInstalled()
        isSystemMailConfigured = !preferences.isICloudMailManuallyUnbound && osCanSend
    }

    /// Explicitly unbinds iCloud Mail inside the app and clears recipient emails
    /// so the user can return to the initial unbound state and re-test the full flow.
    public func unbindICloudMail() {
        var updated = preferences
        updated.isICloudMailManuallyUnbound = true
        updated.primaryRecipientEmail = ""
        updated.secondaryRecipientEmail = ""
        preferences = updated
        isSystemMailConfigured = false
        persistSnapshot()
        showToast(L10n.tr("vault.toast.unbind_done"))
    }

    /// Re-checks iOS Mail availability and clears any manual unbind flag if iCloud Mail is enabled on the device.
    @discardableResult
    public func rebindAndRefreshSystemMail() -> Bool {
        let osCanSend = mailChecker.canSendSystemMail()
        isDefaultMailAppInstalled = osCanSend || mailChecker.isDefaultMailAppInstalled()
        if osCanSend {
            if preferences.isICloudMailManuallyUnbound {
                preferences.isICloudMailManuallyUnbound = false
                persistSnapshot()
            }
            isSystemMailConfigured = true
            return true
        } else {
            isSystemMailConfigured = false
            return false
        }
    }

    public var hasConfiguredRecipientEmail: Bool {
        !preferences.activeRecipientEmails.isEmpty
    }

    /// Both Apple Mail account binding AND at least 1 recipient email must be ready
    /// before the user is allowed to start a passcode rotation.
    public var isMailBackupReady: Bool {
        isSystemMailConfigured && hasConfiguredRecipientEmail
    }

    /// Context-aware prompt copy depending on which step is still missing.
    public var missingMailBannerTitle: String {
        if isSystemMailConfigured && !hasConfiguredRecipientEmail {
            return L10n.tr("mail.missing_banner.recipient")
        }
        return L10n.tr("mail.missing_banner.icloud")
    }

    public var missingMailPrimaryButtonTitle: String {
        if isSystemMailConfigured && !hasConfiguredRecipientEmail {
            return L10n.tr("mail.missing_btn.recipient")
        }
        return L10n.tr("mail.missing_btn.icloud")
    }

    public var missingMailShortButtonTitle: String {
        if isSystemMailConfigured && !hasConfiguredRecipientEmail {
            return L10n.tr("mail.missing_short_btn.recipient")
        }
        return L10n.tr("mail.missing_short_btn.icloud")
    }

    public var missingMailActionIcon: String {
        if isSystemMailConfigured && !hasConfiguredRecipientEmail {
            return "envelope.badge.fill"
        }
        return "icloud.fill"
    }

    // MARK: - Persistence

    public func load() {
        do {
            let snapshot = try storage.loadSnapshot()
            self.devices = snapshot.devices
            self.accounts = snapshot.accounts
            self.preferences = snapshot.preferences
        } catch {
            self.errorMessage = L10n.tr("vault.error.load_failed_fmt", error.localizedDescription)
        }
    }

    public func savePreferences(_ updated: AppPreferences) {
        self.preferences = updated
        persistSnapshot()
    }

    private func persistSnapshot() {
        do {
            let snapshot = VaultSnapshot(devices: devices, accounts: accounts, preferences: preferences)
            try storage.saveSnapshot(snapshot)
        } catch {
            self.errorMessage = L10n.tr("vault.error.save_failed_fmt", error.localizedDescription)
        }
    }

    // MARK: - Derived Summary Counters

    public var devicesWithPendingRotation: [ManagedDevice] {
        devices.filter { $0.pendingEntry != nil }
    }

    public var devicesDueForRotation: [ManagedDevice] {
        devices.filter { $0.isRotationDue() }
    }

    public var devicesNeedingEmailBackup: [ManagedDevice] {
        devices.filter { $0.needsEmailBackup }
    }

    public var accountsPendingPurge: [AccountRecord] {
        accounts.filter { $0.status == .pendingEmailPurge }
    }

    public var splitSecuredAccountsCount: Int {
        accounts.filter { $0.status == .splitSecured }.count
    }

    /// Real-time self-audit: counts how many `splitSecured` accounts still have any password
    /// readable in Keychain (MUST always be 0).
    public var residualPasswordsInSplitAccounts: Int {
        accounts.filter { account in
            guard account.status == .splitSecured else { return false }
            if let sid = account.tempPasswordSecretID, (try? secretStore.loadSecret(forKey: sid)) != nil {
                return true
            }
            return false
        }.count
    }

    public func account(withID id: UUID) -> AccountRecord? {
        accounts.first(where: { $0.id == id })
    }

    // MARK: - All-Platform Account Vault (Split-Storage: Email Password + Immediate Local Purge)

    @discardableResult
    public func addAccountRecord(
        platformName: String,
        accountIdentifier: String,
        password: String,
        note: String = ""
    ) throws -> AccountRecord {
        let trimmedPlatform = platformName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAccount = accountIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedPlatform.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_platform"))
        }
        guard !trimmedAccount.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_account"))
        }
        guard !trimmedPassword.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_password"))
        }

        let existingCodes = Set(accounts.map(\.recordCode))
        let recordCode = AccountRecordCodeGenerator.generateUniqueCode(existingCodes: existingCodes)
        let secretID = "acct_tmp_\(UUID().uuidString)"
        try secretStore.saveSecret(trimmedPassword, forKey: secretID)

        let now = Date()
        let record = AccountRecord(
            recordCode: recordCode,
            platformName: trimmedPlatform,
            accountIdentifier: trimmedAccount,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            revision: 1,
            status: .pendingEmailPurge,
            tempPasswordSecretID: secretID,
            createdAt: now,
            updatedAt: now
        )
        accounts.insert(record, at: 0)
        persistSnapshot()
        return record
    }

    public func updateAccountMetadata(
        id: UUID,
        platformName: String,
        accountIdentifier: String,
        note: String
    ) throws {
        guard let idx = accounts.firstIndex(where: { $0.id == id }) else {
            throw VaultError.deviceNotFound
        }
        let trimmedPlatform = platformName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAccount = accountIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPlatform.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_platform"))
        }
        guard !trimmedAccount.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_account"))
        }
        accounts[idx].platformName = trimmedPlatform
        accounts[idx].accountIdentifier = trimmedAccount
        accounts[idx].note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        accounts[idx].updatedAt = Date()
        persistSnapshot()
    }

    /// Stages a new password for an existing account record so it can be emailed under the SAME `recordCode`
    /// and immediately purged locally once sent.
    public func stageNewPasswordForAccount(id: UUID, newPassword: String) throws {
        guard let idx = accounts.firstIndex(where: { $0.id == id }) else {
            throw VaultError.deviceNotFound
        }
        let trimmed = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_password"))
        }
        if let oldSecret = accounts[idx].tempPasswordSecretID {
            try? secretStore.deleteSecret(forKey: oldSecret)
        }
        let secretID = "acct_tmp_\(UUID().uuidString)"
        try secretStore.saveSecret(trimmed, forKey: secretID)

        if accounts[idx].status == .splitSecured {
            accounts[idx].revision += 1
        }
        accounts[idx].status = .pendingEmailPurge
        accounts[idx].tempPasswordSecretID = secretID
        accounts[idx].updatedAt = Date()
        persistSnapshot()
    }

    public func makeAccountSplitMailDraft(for accountID: UUID) throws -> MailBackupDraft {
        refreshSystemMailAvailability()
        guard isMailBackupReady else {
            throw VaultError.mailBackupNotReady
        }
        guard let record = account(withID: accountID) else {
            throw VaultError.deviceNotFound
        }
        guard let secretID = record.tempPasswordSecretID,
              let password = try secretStore.loadSecret(forKey: secretID) else {
            throw VaultError.secretMissing
        }
        return MailBackupFormatter.makeAccountSplitDraft(
            account: record,
            password: password,
            preferences: preferences
        )
    }

    /// Called immediately after the backup email is confirmed `.sent`:
    /// 1. Permanently deletes the password from local Keychain.
    /// 2. Clears `tempPasswordSecretID` and marks status `.splitSecured`.
    public func completeAccountSplitBackupAndPurgeLocalPassword(
        accountID: UUID,
        recipients: [String],
        now: Date = Date()
    ) {
        guard let idx = accounts.firstIndex(where: { $0.id == accountID }) else { return }
        if let secretID = accounts[idx].tempPasswordSecretID {
            try? secretStore.deleteSecret(forKey: secretID)
        }
        accounts[idx].tempPasswordSecretID = nil
        accounts[idx].status = .splitSecured
        accounts[idx].lastEmailSentAt = now
        accounts[idx].lastEmailRecipients = recipients
        accounts[idx].updatedAt = now
        persistSnapshot()
        showToast(L10n.tr("vault.toast.account_purged_fmt", accounts[idx].recordCode))
    }

    public func deleteAccountRecord(id: UUID) {
        guard let idx = accounts.firstIndex(where: { $0.id == id }) else { return }
        let removed = accounts.remove(at: idx)
        if let secretID = removed.tempPasswordSecretID {
            try? secretStore.deleteSecret(forKey: secretID)
        }
        persistSnapshot()
    }

    public func generateStrongAccountPassword(length: Int = 12, includeSymbols: Bool = true) -> String {
        generator.generateAccountPassword(length: length, includeSymbols: includeSymbols)
    }

    public func device(withID id: UUID) -> ManagedDevice? {
        devices.first(where: { $0.id == id })
    }

    // MARK: - Secret Access

    public func loadPasscode(for entry: PasscodeEntry?) -> String? {
        guard let secretID = entry?.secretID else { return nil }
        return try? secretStore.loadSecret(forKey: secretID)
    }

    public func recentPasscodes(for device: ManagedDevice) -> [String] {
        var result: [String] = []
        if let current = loadPasscode(for: device.currentEntry) {
            result.append(current)
        }
        for item in device.history {
            if let value = loadPasscode(for: item) {
                result.append(value)
            }
        }
        return result
    }

    // MARK: - Device CRUD

    @discardableResult
    public func addDevice(
        name: String,
        ownerLabel: String,
        kind: DeviceKind,
        policy: PasscodePolicy,
        reminderIntervalDays: Int,
        reminderHour: Int,
        reminderMinute: Int,
        initialPasscode: String?
    ) throws -> ManagedDevice {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_device_name"))
        }

        let now = Date()
        var currentEntry: PasscodeEntry?
        if let rawPasscode = initialPasscode?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPasscode.isEmpty {
            let entry = PasscodeEntry(
                revision: 1,
                format: policy.format,
                length: rawPasscode.count,
                createdAt: now,
                activatedAt: now,
                note: L10n.tr("vault.initial_note"),
                emailStatus: .notSent
            )
            try secretStore.saveSecret(rawPasscode, forKey: entry.secretID)
            currentEntry = entry
        }

        let newDevice = ManagedDevice(
            name: trimmedName,
            ownerLabel: ownerLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind,
            policy: policy,
            reminderIntervalDays: max(0, reminderIntervalDays),
            reminderHour: reminderHour,
            reminderMinute: reminderMinute,
            currentEntry: currentEntry,
            createdAt: now,
            updatedAt: now
        )

        devices.append(newDevice)
        persistSnapshot()
        scheduleReminderSync(requestPermission: reminderIntervalDays > 0)
        return newDevice
    }

    public func updateDevice(
        id: UUID,
        name: String,
        ownerLabel: String,
        kind: DeviceKind,
        policy: PasscodePolicy,
        reminderIntervalDays: Int,
        reminderHour: Int,
        reminderMinute: Int
    ) throws {
        guard let idx = devices.firstIndex(where: { $0.id == id }) else {
            throw VaultError.deviceNotFound
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.enter_device_name"))
        }

        devices[idx].name = trimmedName
        devices[idx].ownerLabel = ownerLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        devices[idx].kind = kind
        devices[idx].policy = policy
        devices[idx].reminderIntervalDays = max(0, reminderIntervalDays)
        devices[idx].reminderHour = reminderHour
        devices[idx].reminderMinute = reminderMinute
        devices[idx].updatedAt = Date()

        persistSnapshot()
        scheduleReminderSync(requestPermission: reminderIntervalDays > 0)
    }

    public func deleteDevice(id: UUID) {
        guard let idx = devices.firstIndex(where: { $0.id == id }) else { return }
        let removed = devices.remove(at: idx)
        for secretID in removed.allSecretIDs {
            try? secretStore.deleteSecret(forKey: secretID)
        }
        persistSnapshot()
        Task {
            await reminderService.cancelReminders(for: removed.id)
        }
    }

    // MARK: - Task 1: Quick "Child Used Device -> Remind Tonight"

    public func markChildUsedDevice(id: UUID, now: Date = Date()) {
        guard let idx = devices.firstIndex(where: { $0.id == id }) else { return }
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = preferences.tonightReminderHour
        components.minute = preferences.tonightReminderMinute

        var targetDate = calendar.date(from: components) ?? now.addingTimeInterval(3600)
        // If tonight's default time has already passed, schedule 2 hours from now (or tomorrow morning if late)
        if targetDate <= now {
            targetDate = now.addingTimeInterval(2 * 3600)
        }

        devices[idx].urgentRotationNote = L10n.tr("vault.child_used_note")
        devices[idx].urgentReminderDate = targetDate
        devices[idx].updatedAt = now
        persistSnapshot()
        scheduleReminderSync(requestPermission: true)

        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        showToast(L10n.tr("vault.toast.urgent_scheduled_fmt", formatter.string(from: targetDate), devices[idx].name))
    }

    public func clearUrgentReminder(id: UUID) {
        guard let idx = devices.firstIndex(where: { $0.id == id }) else { return }
        devices[idx].urgentRotationNote = nil
        devices[idx].urgentReminderDate = nil
        devices[idx].updatedAt = Date()
        persistSnapshot()
        scheduleReminderSync(requestPermission: false)
    }

    // MARK: - Task 2: Generate & Stage Pending Passcode (Does NOT overwrite current passcode!)

    public func generateCandidatePasscode(for deviceID: UUID, customPolicy: PasscodePolicy? = nil) throws -> String {
        guard let device = device(withID: deviceID) else {
            throw VaultError.deviceNotFound
        }
        let policy = customPolicy ?? device.policy
        let recent = recentPasscodes(for: device)
        return try generator.generate(policy: policy, recentPasscodes: recent)
    }

    public func evaluateStrength(of passcode: String) -> PasscodeStrength {
        generator.evaluateStrength(of: passcode)
    }

    /// Saves a candidate passcode as `pendingEntry` while keeping `currentEntry` intact
    /// so the parent can still view the old passcode when changing it in iOS Settings.
    @discardableResult
    public func stagePendingPasscode(
        for deviceID: UUID,
        passcode: String,
        format: PasscodeFormat,
        note: String = ""
    ) throws -> PasscodeEntry {
        refreshSystemMailAvailability()
        guard isMailBackupReady else {
            throw VaultError.mailBackupNotReady
        }
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else {
            throw VaultError.deviceNotFound
        }
        let trimmed = passcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else {
            throw VaultError.invalidPasscode(L10n.tr("vault.error.passcode_min_4"))
        }

        // Remove any previous abandoned pending secret
        if let oldPending = devices[idx].pendingEntry {
            try? secretStore.deleteSecret(forKey: oldPending.secretID)
        }

        let revision = max(
            (devices[idx].history.map(\.revision).max() ?? 0),
            (devices[idx].currentEntry?.revision ?? 0)
        ) + 1

        let entry = PasscodeEntry(
            revision: revision,
            format: format,
            length: trimmed.count,
            createdAt: Date(),
            activatedAt: nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            emailStatus: .notSent
        )

        try secretStore.saveSecret(trimmed, forKey: entry.secretID)
        devices[idx].pendingEntry = entry
        devices[idx].updatedAt = Date()
        persistSnapshot()
        return entry
    }

    public func cancelPendingPasscode(for deviceID: UUID) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        if let pending = devices[idx].pendingEntry {
            try? secretStore.deleteSecret(forKey: pending.secretID)
        }
        devices[idx].pendingEntry = nil
        devices[idx].updatedAt = Date()
        persistSnapshot()
    }

    // MARK: - Task 3: Confirm Updated in iOS Settings -> Activate & Build Email Draft

    /// Called ONLY after the parent confirms they have finished changing the lockscreen
    /// passcode in iOS Settings. Promotes `pendingEntry` to `currentEntry`, archives old
    /// current entry into `history`, clears urgent flag, resets periodic reminder, and
    /// returns the `MailBackupDraft` containing ONLY the latest passcode.
    public func confirmPendingPasscodeApplied(
        for deviceID: UUID,
        noteOverride: String? = nil,
        now: Date = Date()
    ) throws -> MailBackupDraft {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else {
            throw VaultError.deviceNotFound
        }
        guard var pending = devices[idx].pendingEntry else {
            throw VaultError.noPendingPasscode
        }
        guard let latestPasscode = try secretStore.loadSecret(forKey: pending.secretID) else {
            throw VaultError.secretMissing
        }

        // Archive previous current entry into history (newest first)
        if let previous = devices[idx].currentEntry {
            devices[idx].history.insert(previous, at: 0)
        }

        pending.activatedAt = now
        if let noteOverride {
            pending.note = noteOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        devices[idx].currentEntry = pending
        devices[idx].pendingEntry = nil
        devices[idx].urgentRotationNote = nil
        devices[idx].urgentReminderDate = nil
        devices[idx].updatedAt = now

        persistSnapshot()
        scheduleReminderSync(requestPermission: devices[idx].reminderIntervalDays > 0)

        return MailBackupFormatter.makeDraft(
            device: devices[idx],
            entry: pending,
            latestPasscode: latestPasscode,
            preferences: preferences
        )
    }

    public func makeCurrentMailBackupDraft(for deviceID: UUID) throws -> MailBackupDraft {
        guard let device = device(withID: deviceID), let current = device.currentEntry else {
            throw VaultError.deviceNotFound
        }
        guard let latestPasscode = try secretStore.loadSecret(forKey: current.secretID) else {
            throw VaultError.secretMissing
        }
        return MailBackupFormatter.makeDraft(
            device: device,
            entry: current,
            latestPasscode: latestPasscode,
            preferences: preferences
        )
    }

    public func markEmailBackedUp(
        deviceID: UUID,
        entryID: UUID,
        status: EmailDeliveryStatus,
        recipients: [String],
        now: Date = Date()
    ) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        if var current = devices[idx].currentEntry, current.id == entryID {
            current.emailStatus = status
            current.emailSentAt = now
            current.emailRecipients = recipients
            devices[idx].currentEntry = current
        } else if let histIdx = devices[idx].history.firstIndex(where: { $0.id == entryID }) {
            devices[idx].history[histIdx].emailStatus = status
            devices[idx].history[histIdx].emailSentAt = now
            devices[idx].history[histIdx].emailRecipients = recipients
        }
        devices[idx].updatedAt = now
        persistSnapshot()
    }

    // MARK: - Helpers

    public func dismissHomeGuideBanner() {
        preferences.hasDismissedHomeGuideBanner = true
        persistSnapshot()
    }

    public func showToast(_ message: String) {
        toastMessage = message
    }

    private func scheduleReminderSync(requestPermission: Bool) {
        let currentDevices = devices
        let service = reminderService
        Task {
            if requestPermission {
                _ = await service.requestAuthorizationIfNeeded()
            }
            await service.syncReminders(for: currentDevices)
        }
    }
}
