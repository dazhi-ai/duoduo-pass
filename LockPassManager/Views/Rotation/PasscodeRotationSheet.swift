import SwiftUI

struct PasscodeRotationSheet: View {
    @Bindable var vault: VaultViewModel
    let deviceID: UUID
    let onOpenGuide: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var candidatePasscode: String = ""
    @State private var selectedFormat: PasscodeFormat = .sixDigitNumeric
    @State private var customLength: Int = 8
    @State private var note: String = ""
    @State private var generationError: String?

    @State private var showConfirmAppliedAlert: Bool = false
    @State private var showCancelPendingAlert: Bool = false
    @State private var activeMailDraft: MailBackupDraft?
    @State private var showSystemMailSheet: Bool = false
    @State private var showFallbackBackupSheet: Bool = false
    @State private var showMailBindingSheet: Bool = false
    @State private var completedBackupStatus: EmailDeliveryStatus?
    @State private var copiedTag: String?

    private var device: ManagedDevice? {
        vault.device(withID: deviceID)
    }

    private var currentStepIndex: Int {
        if completedBackupStatus != nil || activeMailDraft != nil {
            return 3
        }
        if device?.pendingEntry != nil {
            return 2
        }
        return 1
    }

    var body: some View {
        NavigationStack {
            Group {
                if let device {
                    ScrollView {
                        VStack(spacing: 18) {
                            RotationStepProgressBar(currentStep: currentStepIndex)

                            if let status = completedBackupStatus {
                                completedCard(device: device, status: status)
                            } else if let pending = device.pendingEntry {
                                stepTwoPendingView(device: device, pending: pending)
                            } else if !vault.isMailBackupReady {
                                blockedMailNotReadyCard
                            } else {
                                stepOneGenerateView(device: device)
                            }
                        }
                        .padding()
                        .frame(maxWidth: 620)
                        .frame(maxWidth: .infinity)
                    }
                    .background(Color(.systemGroupedBackground))
                } else {
                    ContentUnavailableView(L10n.tr("rotate.not_found"), systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle(L10n.tr("rotate.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(completedBackupStatus != nil ? L10n.tr("common.done") : L10n.tr("common.close")) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                bootstrapInitialCandidate()
            }
            .alert(L10n.tr("rotate.confirm_alert.title"), isPresented: $showConfirmAppliedAlert) {
                Button(L10n.tr("common.cancel"), role: .cancel) {}
                Button(L10n.tr("rotate.confirm_alert.btn"), role: .none) {
                    confirmAppliedAndTriggerMail()
                }
            } message: {
                let grouped = PasscodeDisplayFormatter.grouped(vault.loadPasscode(for: device?.pendingEntry) ?? "")
                Text(L10n.tr("rotate.confirm_alert.msg_fmt", grouped))
            }
            .alert(L10n.tr("rotate.cancel_alert.title"), isPresented: $showCancelPendingAlert) {
                Button(L10n.tr("rotate.cancel_alert.keep"), role: .cancel) {}
                Button(L10n.tr("rotate.cancel_alert.discard"), role: .destructive) {
                    vault.cancelPendingPasscode(for: deviceID)
                    bootstrapInitialCandidate()
                }
            } message: {
                Text(L10n.tr("rotate.cancel_alert.msg"))
            }
            .sheet(isPresented: $showSystemMailSheet) {
                if let draft = activeMailDraft {
                    SystemMailComposeSheet(draft: draft) { outcome in
                        showSystemMailSheet = false
                        switch outcome {
                        case .sent:
                            vault.markEmailBackedUp(
                                deviceID: draft.deviceID,
                                entryID: draft.entryID,
                                status: .sentViaSystemMail,
                                recipients: draft.recipients
                            )
                            completedBackupStatus = .sentViaSystemMail
                        case .savedDraft, .cancelled, .failed:
                            completedBackupStatus = .notSent
                        }
                    }
                }
            }
            .sheet(isPresented: $showMailBindingSheet) {
                MailBindingSetupSheet(
                    vault: vault,
                    isBlockingRotation: true,
                    onReadyToProceed: {
                        bootstrapInitialCandidate()
                    }
                )
            }
            .sheet(isPresented: $showFallbackBackupSheet) {
                if let draft = activeMailDraft {
                    MailBackupFallbackSheet(
                        draft: draft,
                        clipboardSeconds: vault.preferences.autoClearClipboardSeconds,
                        onMarkBackedUp: {
                            vault.markEmailBackedUp(
                                deviceID: draft.deviceID,
                                entryID: draft.entryID,
                                status: .sharedManually,
                                recipients: draft.recipients
                            )
                            completedBackupStatus = .sharedManually
                        },
                        onOpenGuide: {
                            dismiss()
                            onOpenGuide()
                        }
                    )
                }
            }
        }
    }

    // MARK: - Blocked When Mail Not Bound

    private var blockedMailNotReadyCard: some View {
        VStack(spacing: 16) {
            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 52))
                .foregroundStyle(.red)
                .padding(.top, 8)

            Text(vault.isSystemMailConfigured ? L10n.tr("rotate.blocked.title_recipient") : L10n.tr("rotate.blocked.title_both"))
                .font(.title3.bold())
                .multilineTextAlignment(.center)

            Text(
                vault.isSystemMailConfigured
                    ? L10n.tr("rotate.blocked.desc_recipient")
                    : L10n.tr("rotate.blocked.desc_both")
            )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                showMailBindingSheet = true
            } label: {
                Label(L10n.tr("rotate.blocked.go_btn_fmt", vault.missingMailPrimaryButtonTitle), systemImage: vault.missingMailActionIcon)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Step 1: Generate Candidate Passcode

    @ViewBuilder
    private func stepOneGenerateView(device: ManagedDevice) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Label(L10n.tr("rotate.s1.device_fmt", device.name), systemImage: device.kind.sfSymbol)
                    .font(.headline)
                Text(L10n.tr("rotate.s1.auto_avoid"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            VStack(spacing: 14) {
                Text(L10n.tr("rotate.s1.candidate"))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Text(candidatePasscode.isEmpty ? "—" : PasscodeDisplayFormatter.grouped(candidatePasscode))
                    .font(.system(size: 38, weight: .bold, design: .monospaced))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.vertical, 6)

                let strength = vault.evaluateStrength(of: candidatePasscode)
                HStack(spacing: 8) {
                    StrengthBadge(strength: strength)
                    Spacer()
                    Button {
                        regenerateCandidate(for: device)
                    } label: {
                        Label(L10n.tr("rotate.s1.reroll"), systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }

                Divider()

                VStack(alignment: .leading, spacing: 10) {
                    Picker(L10n.tr("device_editor.format_label"), selection: $selectedFormat) {
                        ForEach(PasscodeFormat.allCases) { format in
                            Text(format.displayName).tag(format)
                        }
                    }
                    .onChange(of: selectedFormat) { _, _ in
                        regenerateCandidate(for: device)
                    }

                    if selectedFormat.supportsCustomLength {
                        Stepper(L10n.tr("device_editor.length_fmt", customLength), value: $customLength, in: 4...12)
                            .onChange(of: customLength) { _, _ in
                                regenerateCandidate(for: device)
                            }
                    }

                    TextField(L10n.tr("rotate.s1.manual_placeholder"), text: $candidatePasscode)
                        .keyboardType(selectedFormat == .alphanumeric ? .asciiCapable : .numberPad)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                        .padding(10)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                    TextField(L10n.tr("rotate.s1.note_placeholder"), text: $note)
                        .padding(10)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                }

                if let generationError {
                    Text(generationError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

            Button {
                stageCandidate(for: device)
            } label: {
                Label(L10n.tr("rotate.s1.lock_btn"), systemImage: "arrow.right.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .disabled(candidatePasscode.trimmingCharacters(in: .whitespacesAndNewlines).count < 4)

            Text(L10n.tr("rotate.s1.hint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - Step 2: Side-by-Side Comparison & Go Change in iOS Settings

    @ViewBuilder
    private func stepTwoPendingView(device: ManagedDevice, pending: PasscodeEntry) -> some View {
        let oldPasscode = vault.loadPasscode(for: device.currentEntry)
        let pendingPasscode = vault.loadPasscode(for: pending) ?? ""

        VStack(alignment: .leading, spacing: 16) {
            // Current Old Passcode Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(L10n.tr("rotate.s2.old_title"), systemImage: "clock.arrow.circlepath")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let oldPasscode {
                        Button {
                            copyWithNotice(oldPasscode, tag: "old")
                        } label: {
                            Label(copiedTag == "old" ? L10n.tr("common.copied") : L10n.tr("common.copy"), systemImage: copiedTag == "old" ? "checkmark" : "doc.on.doc")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if let oldPasscode {
                    Text(PasscodeDisplayFormatter.grouped(oldPasscode))
                        .font(.system(size: 34, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 6)
                } else {
                    Text(L10n.tr("rotate.s2.no_old"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

            // Pending New Passcode Card (Highlighted)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(L10n.tr("rotate.s2.new_title"), systemImage: "sparkles")
                        .font(.subheadline.bold())
                        .foregroundStyle(.blue)
                    Spacer()
                    Button {
                        copyWithNotice(pendingPasscode, tag: "new")
                    } label: {
                        Label(copiedTag == "new" ? L10n.tr("common.copied") : L10n.tr("common.copy"), systemImage: copiedTag == "new" ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Text(PasscodeDisplayFormatter.grouped(pendingPasscode))
                    .font(.system(size: 40, weight: .bold, design: .monospaced))
                    .foregroundStyle(.blue)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)

                if !pending.note.isEmpty {
                    Text(L10n.tr("rotate.s2.note_fmt", pending.note))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.blue.opacity(0.35), lineWidth: 1.5)
            )

            // Step-by-step instructions
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("rotate.s2.steps_title"))
                    .font(.subheadline.bold())
                Text(L10n.tr("rotate.s2.step1"))
                Text(L10n.tr("rotate.s2.step2"))
                Text(L10n.tr("rotate.s2.step3"))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            if vault.preferences.activeRecipientEmails.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.orange)
                    Text(L10n.tr("rotate.s2.no_recipient_warn"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            }

            // Primary Step 3 Confirmation Button
            Button {
                showConfirmAppliedAlert = true
            } label: {
                Label(L10n.tr("rotate.s2.confirm_btn"), systemImage: "checkmark.shield.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            HStack(spacing: 12) {
                Button(L10n.tr("rotate.s2.later_btn")) {
                    dismiss()
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .buttonStyle(.bordered)

                Button(L10n.tr("rotate.s2.cancel_btn"), role: .destructive) {
                    showCancelPendingAlert = true
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - Step 3: Completion Card

    @ViewBuilder
    private func completedCard(device: ManagedDevice, status: EmailDeliveryStatus) -> some View {
        let latest = vault.loadPasscode(for: device.currentEntry) ?? ""

        VStack(spacing: 18) {
            Image(systemName: status.isBackedUp ? "checkmark.seal.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(status.isBackedUp ? .green : .orange)
                .padding(.top, 8)

            Text(status.isBackedUp ? L10n.tr("rotate.s3.done_title") : L10n.tr("rotate.s3.unsent_title"))
                .font(.title3.bold())
                .multilineTextAlignment(.center)

            Text(
                status.isBackedUp
                    ? L10n.tr("rotate.s3.done_desc_fmt", device.name)
                    : L10n.tr("rotate.s3.unsent_desc_fmt", device.name)
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                Text(L10n.tr("rotate.s3.active_label"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(PasscodeDisplayFormatter.grouped(latest))
                    .font(.system(size: 32, weight: .bold, design: .monospaced))
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            if !status.isBackedUp {
                Button {
                    triggerMailPresentation()
                } label: {
                    Label(L10n.tr("rotate.s3.resend_btn"), systemImage: "envelope.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
            }

            Button {
                dismiss()
            } label: {
                Text(L10n.tr("rotate.s3.back_btn"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Actions

    private func bootstrapInitialCandidate() {
        guard let device else { return }
        selectedFormat = device.policy.format
        customLength = device.policy.customLength
        if device.pendingEntry == nil && candidatePasscode.isEmpty {
            regenerateCandidate(for: device)
        }
    }

    private func regenerateCandidate(for device: ManagedDevice) {
        generationError = nil
        var policy = device.policy
        policy.format = selectedFormat
        policy.customLength = customLength
        do {
            candidatePasscode = try vault.generateCandidatePasscode(for: device.id, customPolicy: policy)
        } catch {
            generationError = error.localizedDescription
        }
    }

    private func stageCandidate(for device: ManagedDevice) {
        generationError = nil
        do {
            try vault.stagePendingPasscode(
                for: device.id,
                passcode: candidatePasscode,
                format: selectedFormat,
                note: note
            )
        } catch {
            generationError = error.localizedDescription
        }
    }

    private func confirmAppliedAndTriggerMail() {
        do {
            let draft = try vault.confirmPendingPasscodeApplied(for: deviceID)
            activeMailDraft = draft
            triggerMailPresentation()
        } catch {
            generationError = error.localizedDescription
        }
    }

    private func triggerMailPresentation() {
        guard activeMailDraft != nil else { return }
        if SystemMailComposeSheet.canSendMail {
            showSystemMailSheet = true
        } else {
            showFallbackBackupSheet = true
        }
    }

    private func copyWithNotice(_ text: String, tag: String) {
        ClipboardService.copySensitive(text, expirationSeconds: vault.preferences.autoClearClipboardSeconds)
        copiedTag = tag
        Task {
            try? await Task.sleep(for: .seconds(2))
            if copiedTag == tag {
                copiedTag = nil
            }
        }
    }
}

private struct RotationStepProgressBar: View {
    let currentStep: Int // 1, 2, 3

    private var titles: [String] {
        [L10n.tr("rotate.step.1"), L10n.tr("rotate.step.2"), L10n.tr("rotate.step.3")]
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...3, id: \.self) { step in
                HStack(spacing: 6) {
                    Circle()
                        .fill(step <= currentStep ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 24, height: 24)
                        .overlay {
                            if step < currentStep {
                                Image(systemName: "checkmark")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            } else {
                                Text("\(step)")
                                    .font(.caption.bold())
                                    .foregroundStyle(step == currentStep ? .white : .secondary)
                            }
                        }

                    Text(titles[step - 1])
                        .font(.caption.weight(step == currentStep ? .bold : .regular))
                        .foregroundStyle(step <= currentStep ? .primary : .secondary)
                }

                if step < 3 {
                    Rectangle()
                        .fill(step < currentStep ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(height: 2)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct StrengthBadge: View {
    let strength: PasscodeStrength

    private var color: Color {
        switch strength.score {
        case 1: return .red
        case 2: return .orange
        case 3: return .blue
        default: return .green
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(L10n.tr("rotate.strength_fmt", strength.label))
                .font(.caption.weight(.medium))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12), in: Capsule())
    }
}
