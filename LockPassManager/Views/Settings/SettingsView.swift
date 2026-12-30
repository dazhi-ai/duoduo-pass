import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct SettingsView: View {
    @Bindable var vault: VaultViewModel
    @Bindable var lockManager: AppLockManager

    @State private var primaryEmail: String = ""
    @State private var secondaryEmail: String = ""
    @State private var subjectPrefix: String = ""
    @State private var tonightTime: Date = Date()
    @State private var isEditingRecipients: Bool = false
    @State private var isSecurityExpanded: Bool = false
    @State private var isMailManageExpanded: Bool = false
    @State private var emailValidationError: String?
    @State private var justRefreshedMail: Bool = false
    @State private var showChangePinSheet: Bool = false
    @State private var showMailBindingSheet: Bool = false
    @State private var showUnbindConfirmAlert: Bool = false

    private var canUnbindMail: Bool {
        vault.isSystemMailConfigured || vault.hasConfiguredRecipientEmail || !vault.preferences.isICloudMailManuallyUnbound
    }

    private var securitySummaryText: String {
        var parts: [String] = []
        if lockManager.availableBiometry != .none && vault.preferences.useBiometrics {
            parts.append(lockManager.availableBiometry.displayName)
        }
        if vault.preferences.lockImmediatelyOnBackground {
            parts.append(L10n.tr("settings.security.bg_short"))
        }
        let secs = vault.preferences.autoClearClipboardSeconds
        let clipText = secs >= 60 && secs % 60 == 0
            ? L10n.tr("settings.security.clip_min_fmt", secs / 60)
            : L10n.tr("settings.security.clip_sec_fmt", secs)
        parts.append(clipText)
        return parts.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            Form {
                // Section 1: Unified compact Mail & Recipients section
                Section {
                    // Slim status bar
                    HStack(spacing: 8) {
                        Image(systemName: vault.isMailBackupReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(vault.isMailBackupReady ? .green : .red)
                        Text(
                            vault.isMailBackupReady
                                ? L10n.tr("settings.mail.ready")
                                : (vault.isSystemMailConfigured ? L10n.tr("settings.mail.need_recipient") : L10n.tr("settings.mail.need_icloud"))
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(vault.isMailBackupReady ? .green : .red)
                        Spacer()
                        if !vault.isMailBackupReady {
                            Button(vault.missingMailPrimaryButtonTitle) {
                                triggerHaptic(.light)
                                showMailBindingSheet = true
                            }
                            .font(.caption.bold())
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .tint(.red)
                        }
                    }

                    // Recipient emails — compact green checkmark summary when bound
                    if vault.hasConfiguredRecipientEmail && !isEditingRecipients {
                        ForEach(Array(vault.preferences.activeRecipientEmails.enumerated()), id: \.offset) { idx, email in
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text(idx == 0 ? L10n.tr("settings.recipient.primary_label") : L10n.tr("settings.recipient.secondary_label"))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.green)
                                Spacer()
                                Text(email)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }

                        Button {
                            triggerHaptic(.light)
                            syncFromPreferences()
                            isEditingRecipients = true
                        } label: {
                            Label(
                                vault.preferences.activeRecipientEmails.count < 2
                                    ? L10n.tr("settings.recipient.add_edit_btn")
                                    : L10n.tr("settings.recipient.edit_btn"),
                                systemImage: vault.preferences.activeRecipientEmails.count < 2 ? "plus.circle" : "pencil"
                            )
                            .font(.footnote.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(TactileBorderedButtonStyle(color: .blue))
                        .padding(.vertical, 2)
                    } else {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.tr("settings.recipient.p1_caption"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(L10n.tr("settings.recipient.p1_placeholder"), text: $primaryEmail)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.tr("settings.recipient.p2_caption"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(L10n.tr("settings.recipient.p2_placeholder"), text: $secondaryEmail)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.tr("settings.recipient.prefix_caption"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(L10n.tr("mail.default_subject_prefix"), text: $subjectPrefix)
                        }

                        if let emailValidationError {
                            Text(emailValidationError)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }

                        HStack(spacing: 10) {
                            if vault.hasConfiguredRecipientEmail {
                                Button {
                                    triggerHaptic(.light)
                                    syncFromPreferences()
                                    emailValidationError = nil
                                    isEditingRecipients = false
                                } label: {
                                    Text(L10n.tr("common.cancel"))
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 18)
                                        .padding(.vertical, 10)
                                }
                                .buttonStyle(TactileBorderedButtonStyle(color: .secondary))
                            }

                            Button {
                                triggerHaptic(.light)
                                saveEmailSettings()
                            } label: {
                                Label(L10n.tr("mail_setup.save_btn"), systemImage: "checkmark")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                            }
                            .buttonStyle(TactileFilledButtonStyle(color: .blue))
                        }
                        .padding(.vertical, 2)
                    }

                    // Collapsed by default: refresh / unbind iCloud mail controls
                    DisclosureGroup(isExpanded: $isMailManageExpanded) {
                        HStack(spacing: 10) {
                            Button {
                                triggerHaptic(.light)
                                let ready = vault.rebindAndRefreshSystemMail()
                                justRefreshedMail = true
                                vault.showToast(ready ? L10n.tr("settings.toast.detect_ok") : L10n.tr("settings.toast.detect_fail"))
                                Task {
                                    try? await Task.sleep(for: .seconds(1.8))
                                    justRefreshedMail = false
                                }
                            } label: {
                                Label(
                                    justRefreshedMail ? L10n.tr("settings.mail_manage.refreshed") : L10n.tr("settings.mail_manage.refresh"),
                                    systemImage: justRefreshedMail ? "checkmark.circle.fill" : "arrow.clockwise"
                                )
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(TactileBorderedButtonStyle(color: justRefreshedMail ? .green : .blue))

                            Button {
                                triggerHaptic(.medium)
                                showUnbindConfirmAlert = true
                            } label: {
                                Label(L10n.tr("settings.mail_manage.unbind"), systemImage: "link.badge.minus")
                                    .font(.footnote.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(TactileBorderedButtonStyle(color: .red))
                            .disabled(!canUnbindMail)
                            .opacity(canUnbindMail ? 1 : 0.45)
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Text(L10n.tr("settings.mail_manage.disclosure"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(L10n.tr("settings.sec.mail"))
                }

                // Section 2: Reminder default (1 concise row)
                Section(L10n.tr("settings.sec.reminder")) {
                    DatePicker(L10n.tr("settings.tonight_picker"), selection: $tonightTime, displayedComponents: .hourAndMinute)
                        .onChange(of: tonightTime) { _, newValue in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            var prefs = vault.preferences
                            prefs.tonightReminderHour = comps.hour ?? 21
                            prefs.tonightReminderMinute = comps.minute ?? 30
                            vault.savePreferences(prefs)
                        }
                }

                // Section 3: Security, anti-peek & clipboard — collapsed by default!
                Section {
                    DisclosureGroup(isExpanded: $isSecurityExpanded) {
                        if lockManager.availableBiometry != .none {
                            Toggle(
                                isOn: Binding(
                                    get: { vault.preferences.useBiometrics },
                                    set: { newValue in
                                        triggerHaptic(.light)
                                        var prefs = vault.preferences
                                        prefs.useBiometrics = newValue
                                        vault.savePreferences(prefs)
                                    }
                                )
                            ) {
                                Label(L10n.tr("lock.unlock_with_fmt", lockManager.availableBiometry.displayName), systemImage: lockManager.availableBiometry.sfSymbol)
                            }
                            .tint(.blue)
                        }

                        Toggle(
                            isOn: Binding(
                                get: { vault.preferences.lockImmediatelyOnBackground },
                                set: { newValue in
                                    triggerHaptic(.light)
                                    var prefs = vault.preferences
                                    prefs.lockImmediatelyOnBackground = newValue
                                    vault.savePreferences(prefs)
                                }
                            )
                        ) {
                            Label(L10n.tr("settings.security.bg_toggle"), systemImage: "lock.rotation")
                        }
                        .tint(.blue)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("settings.security.clip_title"))
                                .font(.subheadline)
                            Picker(
                                L10n.tr("settings.security.clip_picker"),
                                selection: Binding(
                                    get: { vault.preferences.autoClearClipboardSeconds },
                                    set: { newValue in
                                        triggerHaptic(.light)
                                        var prefs = vault.preferences
                                        prefs.autoClearClipboardSeconds = newValue
                                        vault.savePreferences(prefs)
                                    }
                                )
                            ) {
                                Text(L10n.tr("settings.security.sec30")).tag(30)
                                Text(L10n.tr("settings.security.sec60")).tag(60)
                                Text(L10n.tr("settings.security.sec90")).tag(90)
                                Text(L10n.tr("settings.security.min3")).tag(180)
                            }
                            .pickerStyle(.segmented)
                        }
                        .padding(.vertical, 4)

                        HStack(spacing: 10) {
                            Button {
                                triggerHaptic(.light)
                                showChangePinSheet = true
                            } label: {
                                Label(L10n.tr("settings.security.change_pin"), systemImage: "key.horizontal.fill")
                                    .font(.footnote.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                            }
                            .buttonStyle(TactileBorderedButtonStyle(color: .blue))

                            Button {
                                triggerHaptic(.medium)
                                lockManager.lock()
                            } label: {
                                Label(L10n.tr("settings.security.lock_now"), systemImage: "lock.fill")
                                    .font(.footnote.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                            }
                            .buttonStyle(TactileBorderedButtonStyle(color: .orange))
                        }
                        .padding(.vertical, 2)

                        Text(L10n.tr("settings.security.note"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("settings.security.title"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(securitySummaryText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                // Section 4: Help & Compact Privacy Status Bar
                Section {
                    NavigationLink {
                        UserGuideView(vault: vault)
                    } label: {
                        Label(L10n.tr("settings.help.guide"), systemImage: "book.pages.fill")
                    }

                    NavigationLink {
                        LocalSecurityProofView(vault: vault)
                    } label: {
                        HStack {
                            Label(L10n.tr("settings.help.proof"), systemImage: "checkmark.shield.fill")
                            Spacer()
                            Text(L10n.tr("settings.help.local_badge"))
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.14), in: Capsule())
                                .foregroundStyle(.green)
                        }
                    }

                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        Label(L10n.tr("policy.nav_title"), systemImage: "doc.text.fill")
                    }
                } header: {
                    Text(L10n.tr("settings.sec.help"))
                } footer: {
                    Text(L10n.tr("settings.help.footer"))
                }
            }
            .navigationTitle(L10n.tr("tab.settings"))
            .onAppear {
                syncFromPreferences()
                isEditingRecipients = !vault.hasConfiguredRecipientEmail
                vault.refreshSystemMailAvailability()
            }
            .sheet(isPresented: $showChangePinSheet) {
                ChangeMasterPinSheet(lockManager: lockManager)
            }
            .sheet(isPresented: $showMailBindingSheet) {
                MailBindingSetupSheet(vault: vault, isBlockingRotation: false, onReadyToProceed: nil)
            }
            .alert(L10n.tr("settings.unbind.title"), isPresented: $showUnbindConfirmAlert) {
                Button(L10n.tr("common.cancel"), role: .cancel) {}
                Button(L10n.tr("settings.unbind.confirm"), role: .destructive) {
                    vault.unbindICloudMail()
                    syncFromPreferences()
                    isEditingRecipients = true
                }
            } message: {
                Text(L10n.tr("settings.unbind.msg"))
            }
        }
    }

    private func syncFromPreferences() {
        primaryEmail = vault.preferences.primaryRecipientEmail
        secondaryEmail = vault.preferences.secondaryRecipientEmail
        subjectPrefix = vault.preferences.emailSubjectPrefix
        tonightTime = Calendar.current.date(
            bySettingHour: vault.preferences.tonightReminderHour,
            minute: vault.preferences.tonightReminderMinute,
            second: 0,
            of: Date()
        ) ?? Date()
    }

    private func saveEmailSettings() {
        emailValidationError = nil
        let p1 = primaryEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let p2 = secondaryEmail.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !p1.isEmpty else {
            emailValidationError = L10n.tr("mail_setup.err.empty")
            return
        }
        guard AppPreferences.isValidEmailFormat(p1) else {
            emailValidationError = L10n.tr("mail_setup.err.p1_invalid")
            return
        }
        if !p2.isEmpty && !AppPreferences.isValidEmailFormat(p2) {
            emailValidationError = L10n.tr("mail_setup.err.p2_invalid")
            return
        }

        var prefs = vault.preferences
        prefs.primaryRecipientEmail = p1
        prefs.secondaryRecipientEmail = p2
        prefs.emailSubjectPrefix = subjectPrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        vault.savePreferences(prefs)

        isEditingRecipients = false
        vault.showToast(L10n.tr("settings.toast.saved_email"))
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: style).impactOccurred()
        #endif
    }
}

/// High-contrast filled button with clear pressed scale & dimming feedback inside SwiftUI Forms.
private struct TactileFilledButtonStyle: ButtonStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(configuration.isPressed ? color.opacity(0.72) : color)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// High-contrast tinted bordered button with unmistakable pressed highlight inside SwiftUI Forms.
private struct TactileBorderedButtonStyle: ButtonStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? .white : color)
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(configuration.isPressed ? color : color.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .stroke(color.opacity(0.42), lineWidth: 1.1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct ChangeMasterPinSheet: View {
    @Bindable var lockManager: AppLockManager
    @Environment(\.dismiss) private var dismiss

    @State private var currentPin: String = ""
    @State private var newPin: String = ""
    @State private var confirmPin: String = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField(L10n.tr("pin_change.current"), text: $currentPin)
                        .keyboardType(.numberPad)
                    SecureField(L10n.tr("pin_change.new"), text: $newPin)
                        .keyboardType(.numberPad)
                    SecureField(L10n.tr("pin_change.confirm"), text: $confirmPin)
                        .keyboardType(.numberPad)
                } footer: {
                    Text(L10n.tr("pin_change.footer"))
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(L10n.tr("pin_change.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.save")) { submit() }
                        .bold()
                }
            }
        }
    }

    private func submit() {
        errorMessage = nil
        let n1 = newPin.trimmingCharacters(in: .whitespacesAndNewlines)
        let n2 = confirmPin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n1.count == 6, n1.allSatisfy(\.isNumber) else {
            errorMessage = L10n.tr("pin_change.err.len")
            return
        }
        guard n1 == n2 else {
            errorMessage = L10n.tr("pin_change.err.mismatch")
            return
        }

        do {
            let changed = try lockManager.changeMasterPin(currentPin: currentPin, newPin: n1)
            if changed {
                dismiss()
            } else {
                errorMessage = L10n.tr("pin_change.err.wrong_current")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
