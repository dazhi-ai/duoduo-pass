import SwiftUI

/// Ultra-clean 2-step setup sheet:
/// 1. Enable free iCloud Mail (shows path confirmation modal BEFORE jumping to iOS Settings)
/// 2. Enter 1–2 recipient emails — collapses cleanly once saved, and auto-dismisses when all ready!
struct MailBindingSetupSheet: View {
    @Bindable var vault: VaultViewModel
    let isBlockingRotation: Bool
    let onReadyToProceed: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var primaryEmail: String = ""
    @State private var secondaryEmail: String = ""
    @State private var isEditingRecipients: Bool = false
    @State private var validationError: String?
    @State private var showJumpConfirmSheet: Bool = false
    @State private var didLaunchSettingsForRebind: Bool = false

    private var isSenderMailReady: Bool {
        vault.isSystemMailConfigured
    }

    private var isRecipientReady: Bool {
        vault.hasConfiguredRecipientEmail
    }

    private var isAllReady: Bool {
        vault.isMailBackupReady
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Step 1: Compact status bar when ready, or minimal guide card when not ready
                    if isSenderMailReady {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(L10n.tr("mail_setup.step1.done"))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.green)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(L10n.tr("mail_setup.step1.title"), systemImage: "icloud.fill")
                                    .font(.subheadline.bold())
                                Spacer()
                                statusChip(ready: false, readyText: L10n.tr("mail_setup.chip.enabled"), pendingText: L10n.tr("mail_setup.chip.disabled"))
                            }

                            Text(L10n.tr("mail_setup.step1.desc"))
                                .font(.footnote)
                                .foregroundStyle(.secondary)

                            ICloudMailGuideDiagramView()

                            HStack(spacing: 10) {
                                Button {
                                    showJumpConfirmSheet = true
                                } label: {
                                    Label(L10n.tr("mail_setup.open_settings_btn"), systemImage: "gearshape.fill")
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)

                                Button {
                                    let ready = vault.rebindAndRefreshSystemMail()
                                    vault.showToast(ready ? L10n.tr("mail_setup.toast.detected") : L10n.tr("mail_setup.toast.not_detected"))
                                } label: {
                                    Label(L10n.tr("common.refresh"), systemImage: "arrow.clockwise")
                                        .font(.subheadline.weight(.medium))
                                        .padding(.vertical, 9)
                                }
                                .buttonStyle(.bordered)
                            }

                            if !vault.isDefaultMailAppInstalled {
                                Button {
                                    iCloudMailSettingsLauncher.openAppStoreMailRecovery()
                                } label: {
                                    Text(L10n.tr("mail_setup.recover_mail_app"))
                                        .font(.caption)
                                }
                                .padding(.top, 2)
                            }
                        }
                        .padding(14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.blue.opacity(0.30), lineWidth: 1)
                        )
                    }

                    // Step 2: Recipient Emails — matches Step 1's sleek green-check status bar once bound!
                    if isRecipientReady && !isEditingRecipients {
                        HStack(alignment: .center, spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("mail_setup.step2.done"))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.green)
                                Text(vault.preferences.activeRecipientEmails.joined(separator: L10n.tr("common.list_separator")))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }

                            Spacer()

                            Button {
                                isEditingRecipients = true
                            } label: {
                                Text(vault.preferences.activeRecipientEmails.count < 2 ? L10n.tr("common.add_or_edit") : L10n.tr("common.edit"))
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(.green)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(L10n.tr("mail_setup.step2.title"), systemImage: "tray.and.arrow.down.fill")
                                    .font(.subheadline.bold())
                                Spacer()
                                statusChip(ready: isRecipientReady, readyText: L10n.tr("mail_setup.chip.bound"), pendingText: L10n.tr("mail_setup.chip.unbound"))
                            }

                            TextField(L10n.tr("mail_setup.primary_placeholder"), text: $primaryEmail)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(11)
                                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                            TextField(L10n.tr("mail_setup.secondary_placeholder"), text: $secondaryEmail)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(11)
                                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                            if let validationError {
                                Text(validationError)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                            }

                            HStack(spacing: 10) {
                                if isRecipientReady {
                                    Button(L10n.tr("common.cancel")) {
                                        primaryEmail = vault.preferences.primaryRecipientEmail
                                        secondaryEmail = vault.preferences.secondaryRecipientEmail
                                        validationError = nil
                                        isEditingRecipients = false
                                    }
                                    .buttonStyle(.bordered)
                                }

                                Button {
                                    saveEmails()
                                } label: {
                                    Label(L10n.tr("mail_setup.save_btn"), systemImage: "checkmark")
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                            }
                        }
                        .padding(14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.blue.opacity(0.28), lineWidth: 1)
                        )
                    }
                }
                .padding()
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(isSenderMailReady ? L10n.tr("mail.missing_btn.recipient") : L10n.tr("mail.missing_btn.icloud"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isAllReady ? L10n.tr("common.done") : L10n.tr("common.close")) {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showJumpConfirmSheet) {
                ICloudSettingsConfirmSheet {
                    didLaunchSettingsForRebind = true
                    iCloudMailSettingsLauncher.openiOSSettings()
                }
            }
            .onAppear {
                primaryEmail = vault.preferences.primaryRecipientEmail
                secondaryEmail = vault.preferences.secondaryRecipientEmail
                isEditingRecipients = !vault.hasConfiguredRecipientEmail
                vault.refreshSystemMailAvailability()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    if didLaunchSettingsForRebind {
                        didLaunchSettingsForRebind = false
                        let ready = vault.rebindAndRefreshSystemMail()
                        if ready && vault.hasConfiguredRecipientEmail {
                            dismiss()
                            onReadyToProceed?()
                        }
                    } else {
                        vault.refreshSystemMailAvailability()
                    }
                }
            }
        }
    }

    private func statusChip(ready: Bool, readyText: String, pendingText: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: ready ? "checkmark.circle.fill" : "xmark.circle.fill")
            Text(ready ? readyText : pendingText)
        }
        .font(.caption.bold())
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background((ready ? Color.green : Color.red).opacity(0.14), in: Capsule())
        .foregroundStyle(ready ? .green : .red)
    }

    private func saveEmails() {
        validationError = nil
        let p1 = primaryEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let p2 = secondaryEmail.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !p1.isEmpty else {
            validationError = L10n.tr("mail_setup.err.empty")
            return
        }
        guard AppPreferences.isValidEmailFormat(p1) else {
            validationError = L10n.tr("mail_setup.err.p1_invalid")
            return
        }
        if !p2.isEmpty && !AppPreferences.isValidEmailFormat(p2) {
            validationError = L10n.tr("mail_setup.err.p2_invalid")
            return
        }

        var prefs = vault.preferences
        prefs.primaryRecipientEmail = p1
        prefs.secondaryRecipientEmail = p2
        vault.savePreferences(prefs)
        vault.refreshSystemMailAvailability()
        isEditingRecipients = false

        // Once both iCloud Mail and recipient email are ready, close this binding sheet immediately!
        if vault.isMailBackupReady {
            vault.showToast(L10n.tr("mail_setup.toast.all_ready"))
            dismiss()
            onReadyToProceed?()
        } else {
            vault.showToast(L10n.tr("mail_setup.toast.need_step1"))
        }
    }
}

/// Reusable confirmation modal shown BEFORE jumping to iOS Settings so the user knows
/// iOS will land on this app's permissions page first and exactly how to reach iCloud Mail in 4 taps.
struct ICloudSettingsConfirmSheet: View {
    let onConfirmOpenSettings: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.tr("icloud_confirm.intro_fmt", L10n.tr("app.name")))
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ICloudMailGuideDiagramView()

                VStack(alignment: .leading, spacing: 8) {
                    stepRow("1", L10n.tr("icloud_confirm.s1"))
                    stepRow("2", L10n.tr("icloud_confirm.s2"))
                    stepRow("3", L10n.tr("icloud_confirm.s3"))
                    stepRow("4", L10n.tr("icloud_confirm.s4"))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                Spacer(minLength: 4)

                Button {
                    dismiss()
                    onConfirmOpenSettings()
                } label: {
                    Label(L10n.tr("icloud_confirm.go_btn"), systemImage: "arrow.up.forward.app.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
            .padding()
            .navigationTitle(L10n.tr("icloud_confirm.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func stepRow(_ num: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Text(num)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(num == "4" ? Color.green : Color.blue, in: Circle())
            Text(text)
                .font(.footnote.weight(.medium))
        }
    }
}
