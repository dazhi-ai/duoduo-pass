import SwiftUI

struct DeviceDetailView: View {
    @Bindable var vault: VaultViewModel
    let deviceID: UUID
    let onOpenGuide: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var revealCurrentPasscode: Bool = false
    @State private var revealedHistoryIDs: Set<UUID> = []
    @State private var showRotationSheet: Bool = false
    @State private var showEditSheet: Bool = false
    @State private var showDeleteAlert: Bool = false
    @State private var copiedCurrent: Bool = false

    @State private var resendDraft: MailBackupDraft?
    @State private var showResendSystemMail: Bool = false
    @State private var showResendFallback: Bool = false
    @State private var showMailBindingSheet: Bool = false

    private var device: ManagedDevice? {
        vault.device(withID: deviceID)
    }

    var body: some View {
        Group {
            if let device {
                ScrollView {
                    VStack(spacing: 16) {
                        if device.pendingEntry != nil {
                            pendingRotationCard(device: device)
                        }

                        currentPasscodeCard(device: device)
                        reminderStrategyCard(device: device)
                        historySection(device: device)
                    }
                    .padding()
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle(device.name)
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button(L10n.tr("common.edit")) {
                            showEditSheet = true
                        }
                        Menu {
                            Button {
                                showEditSheet = true
                            } label: {
                                Label(L10n.tr("detail.menu.edit"), systemImage: "slider.horizontal.3")
                            }
                            Button(role: .destructive) {
                                showDeleteAlert = true
                            } label: {
                                Label(L10n.tr("detail.menu.delete"), systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showRotationSheet) {
                    PasscodeRotationSheet(vault: vault, deviceID: device.id, onOpenGuide: onOpenGuide)
                }
                .sheet(isPresented: $showMailBindingSheet) {
                    MailBindingSetupSheet(
                        vault: vault,
                        isBlockingRotation: true,
                        onReadyToProceed: {
                            showRotationSheet = true
                        }
                    )
                }
                .sheet(isPresented: $showEditSheet) {
                    DeviceEditorSheet(vault: vault, existingDevice: device)
                }
                .sheet(isPresented: $showResendSystemMail) {
                    if let draft = resendDraft {
                        SystemMailComposeSheet(draft: draft) { outcome in
                            showResendSystemMail = false
                            if case .sent = outcome {
                                vault.markEmailBackedUp(
                                    deviceID: draft.deviceID,
                                    entryID: draft.entryID,
                                    status: .sentViaSystemMail,
                                    recipients: draft.recipients
                                )
                                vault.showToast(L10n.tr("detail.toast.mail_sent"))
                            }
                        }
                    }
                }
                .sheet(isPresented: $showResendFallback) {
                    if let draft = resendDraft {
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
                                vault.showToast(L10n.tr("detail.toast.marked_backed_up"))
                            },
                            onOpenGuide: onOpenGuide
                        )
                    }
                }
                .alert(L10n.tr("detail.delete_title_fmt", device.name), isPresented: $showDeleteAlert) {
                    Button(L10n.tr("common.cancel"), role: .cancel) {}
                    Button(L10n.tr("common.confirm_delete"), role: .destructive) {
                        vault.deleteDevice(id: device.id)
                        dismiss()
                    }
                } message: {
                    Text(L10n.tr("detail.delete_msg"))
                }
            } else {
                ContentUnavailableView(L10n.tr("detail.deleted_placeholder"), systemImage: "iphone.slash")
            }
        }
    }

    // MARK: - Pending Rotation Banner Card

    private func pendingRotationCard(device: ManagedDevice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)
                Text(L10n.tr("detail.pending.title"))
                    .font(.headline)
            }

            Text(L10n.tr("detail.pending.desc_fmt", device.name))
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button {
                showRotationSheet = true
            } label: {
                Label(L10n.tr("detail.pending.continue_btn"), systemImage: "arrow.right.circle.fill")
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
        .padding(16)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Current Passcode Card

    @ViewBuilder
    private func currentPasscodeCard(device: ManagedDevice) -> some View {
        let currentEntry = device.currentEntry
        let currentPasscode = vault.loadPasscode(for: currentEntry)

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(
                    device.ownerLabel.isEmpty ? device.kind.displayName : "\(device.kind.displayName) · \(device.ownerLabel)",
                    systemImage: device.kind.sfSymbol
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

                Spacer()

                if let entry = currentEntry {
                    Text(entry.emailStatus.shortBadge)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            (entry.emailStatus.isBackedUp ? Color.green : Color.orange).opacity(0.15),
                            in: Capsule()
                        )
                        .foregroundStyle(entry.emailStatus.isBackedUp ? .green : .orange)
                }
            }

            if let entry = currentEntry, let passcode = currentPasscode {
                VStack(spacing: 8) {
                    Text(
                        revealCurrentPasscode
                            ? PasscodeDisplayFormatter.grouped(passcode)
                            : PasscodeDisplayFormatter.masked(length: entry.length)
                    )
                    .font(.system(size: 36, weight: .bold, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            revealCurrentPasscode.toggle()
                        }
                    }

                    Text(revealCurrentPasscode ? L10n.tr("detail.tap_to_hide") : L10n.tr("detail.tap_to_show"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            revealCurrentPasscode.toggle()
                        }
                    } label: {
                        Label(revealCurrentPasscode ? L10n.tr("common.hide") : L10n.tr("common.show"), systemImage: revealCurrentPasscode ? "eye.slash" : "eye")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        ClipboardService.copySensitive(passcode, expirationSeconds: vault.preferences.autoClearClipboardSeconds)
                        copiedCurrent = true
                        vault.showToast(L10n.tr("detail.toast.copied_fmt", vault.preferences.autoClearClipboardSeconds))
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copiedCurrent = false
                        }
                    } label: {
                        Label(copiedCurrent ? L10n.tr("common.copied") : L10n.tr("detail.safe_copy"), systemImage: copiedCurrent ? "checkmark" : "doc.on.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        prepareAndSendCurrentBackup(for: device.id)
                    } label: {
                        Label(entry.emailStatus.isBackedUp ? L10n.tr("detail.resend_mail") : L10n.tr("detail.send_mail_now"), systemImage: "envelope")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(entry.emailStatus.isBackedUp ? .blue : .orange)
                }
                .font(.subheadline)

                if let activated = entry.activatedAt ?? Optional(entry.createdAt) {
                    HStack {
                        Text(L10n.tr("detail.revision_time_fmt", entry.revision, Self.dateFormatter.string(from: activated)))
                        Spacer()
                        if let days = device.daysSinceLastChange() {
                            Text(days == 0 ? L10n.tr("card.updated_today") : L10n.tr("card.used_days_fmt", days))
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else {
                Text(L10n.tr("detail.no_passcode"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            }

            if !vault.isMailBackupReady && device.pendingEntry == nil {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(
                        vault.isSystemMailConfigured
                            ? L10n.tr("detail.mail_warn_recipient")
                            : L10n.tr("detail.mail_warn_both")
                    )
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }

            Button {
                vault.refreshSystemMailAvailability()
                if vault.isMailBackupReady || device.pendingEntry != nil {
                    showRotationSheet = true
                } else {
                    showMailBindingSheet = true
                }
            } label: {
                if !vault.isMailBackupReady && device.pendingEntry == nil {
                    Label(L10n.tr("detail.primary_need_mail_fmt", vault.missingMailPrimaryButtonTitle), systemImage: vault.missingMailActionIcon)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                } else {
                    Label(
                        device.pendingEntry == nil ? L10n.tr("detail.primary_rotate") : L10n.tr("detail.primary_continue_pending"),
                        systemImage: "key.radiowaves.forward.fill"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(!vault.isMailBackupReady && device.pendingEntry == nil ? .red : .blue)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Task 1: Reminder Policy Card

    private func reminderStrategyCard(device: ManagedDevice) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(L10n.tr("detail.reminder.header"), systemImage: "bell.badge.fill")
                    .font(.headline)
                Spacer()
                Button(L10n.tr("common.change")) {
                    showEditSheet = true
                }
                .font(.subheadline)
            }

            HStack {
                Text(L10n.tr("detail.reminder.periodic"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(device.reminderSummary)
                    .font(.subheadline.weight(.medium))
            }

            if let nextDate = device.nextScheduledRotationDate {
                HStack {
                    Text(L10n.tr("detail.reminder.next"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(Self.shortDateFormatter.string(from: nextDate))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(device.isRotationDue() ? .red : .primary)
                }
            }

            if let urgentNote = device.urgentRotationNote {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "figure.and.child.holdinghands")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(urgentNote)
                            .font(.footnote.weight(.medium))
                        if let urgentDate = device.urgentReminderDate {
                            Text(L10n.tr("detail.reminder.urgent_at_fmt", Self.dateFormatter.string(from: urgentDate)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button(L10n.tr("common.cancel")) {
                        vault.clearUrgentReminder(id: device.id)
                    }
                    .font(.caption)
                }
                .padding(10)
                .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            } else {
                Button {
                    vault.markChildUsedDevice(id: device.id)
                } label: {
                    Label(
                        L10n.tr(
                            "detail.reminder.tonight_btn_fmt",
                            vault.preferences.tonightReminderHour,
                            vault.preferences.tonightReminderMinute
                        ),
                        systemImage: "figure.and.child.holdinghands"
                    )
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .tint(.orange)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - History Section

    private func historySection(device: ManagedDevice) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(L10n.tr("detail.history.header"), systemImage: "clock.arrow.circlepath")
                    .font(.headline)
                Spacer()
                Text(L10n.tr("detail.history.count_fmt", device.history.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if device.history.isEmpty {
                Text(L10n.tr("detail.history.empty"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 10) {
                    ForEach(device.history) { item in
                        let isRevealed = revealedHistoryIDs.contains(item.id)
                        let rawSecret = vault.loadPasscode(for: item)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(L10n.tr("detail.history.rev_fmt", item.revision))
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.secondary.opacity(0.14), in: Capsule())

                                Text(Self.dateFormatter.string(from: item.activatedAt ?? item.createdAt))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                Spacer()

                                Button(isRevealed ? L10n.tr("common.hide") : L10n.tr("common.view")) {
                                    if isRevealed {
                                        revealedHistoryIDs.remove(item.id)
                                    } else {
                                        revealedHistoryIDs.insert(item.id)
                                    }
                                }
                                .font(.caption)
                            }

                            HStack {
                                Text(
                                    isRevealed
                                        ? PasscodeDisplayFormatter.grouped(rawSecret ?? L10n.tr("detail.history.cleared"))
                                        : PasscodeDisplayFormatter.masked(length: item.length)
                                )
                                .font(.system(.body, design: .monospaced).weight(.semibold))

                                Spacer()

                                Text(item.emailStatus.shortBadge)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            if !item.note.isEmpty {
                                Text(item.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Resend Mail Helper

    private func prepareAndSendCurrentBackup(for deviceID: UUID) {
        vault.refreshSystemMailAvailability()
        guard vault.isMailBackupReady else {
            showMailBindingSheet = true
            return
        }
        do {
            let draft = try vault.makeCurrentMailBackupDraft(for: deviceID)
            resendDraft = draft
            showResendSystemMail = true
        } catch {
            vault.errorMessage = error.localizedDescription
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("MdHm")
        return formatter
    }()
}
