import SwiftUI

enum VaultMode: String, CaseIterable, Identifiable {
    case lockscreen
    case accounts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lockscreen: return L10n.tr("tab.lockscreen")
        case .accounts: return L10n.tr("tab.accounts")
        }
    }

    var fullNavTitle: String {
        switch self {
        case .lockscreen: return L10n.tr("app.name")
        case .accounts: return L10n.tr("nav.accounts_title")
        }
    }

    var icon: String {
        switch self {
        case .lockscreen: return "ipad.and.iphone"
        case .accounts: return "person.badge.key.fill"
        }
    }
}

struct DeviceListView: View {
    @Bindable var vault: VaultViewModel
    @Binding var selectedTab: AppTab
    let mode: VaultMode

    @State private var showAddDeviceSheet: Bool = false
    @State private var rotationDeviceID: UUID?
    @State private var showGuidePage: Bool = false
    @State private var showSecurityProofPage: Bool = false
    @State private var showMailBindingSheet: Bool = false
    @State private var mailBindingIsBlocking: Bool = false
    @State private var blockedTargetDeviceID: UUID?
    @State private var blockedTargetAccountID: UUID?

    // Account vault sheets
    @State private var accountEditorMode: AccountEditorMode?
    @State private var activeAccountMailDraft: MailBackupDraft?
    @State private var showAccountMailComposer: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 1. Prominent iCloud Free Mail Readiness Status Card
                    mailReadinessStatusCard

                    // 2. Quick Guide + Zero-Network Security Proof row
                    homeGuideEntryCard

                    // 3. Mode-specific content (dedicated top-level bottom tab!)
                    if mode == .lockscreen {
                        lockscreenModeContent
                    } else {
                        AccountVaultSectionView(
                            vault: vault,
                            onRequestAdd: {
                                accountEditorMode = .create
                            },
                            onRequestSendMail: { accountID in
                                handleAccountMailRequest(for: accountID)
                            },
                            onRequestEditMetadata: { record in
                                accountEditorMode = .editMetadata(record)
                            },
                            onRequestRotatePassword: { record in
                                accountEditorMode = .rotatePassword(record)
                            },
                            onOpenSecurityProof: {
                                showSecurityProofPage = true
                            }
                        )
                    }
                }
                .padding()
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(mode.fullNavTitle)
            .onAppear {
                vault.refreshSystemMailAvailability()
            }
            .toolbar {
                // Top-right: Context-aware Add button (no hidden top-left dropdown!)
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if mode == .lockscreen {
                            showAddDeviceSheet = true
                        } else {
                            accountEditorMode = .create
                        }
                    } label: {
                        Label(
                            mode == .lockscreen ? L10n.tr("home.add_device") : L10n.tr("home.add_account"),
                            systemImage: "plus.circle.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .navigationDestination(isPresented: $showGuidePage) {
                UserGuideView(vault: vault)
            }
            .navigationDestination(isPresented: $showSecurityProofPage) {
                LocalSecurityProofView(vault: vault)
            }
            .sheet(isPresented: $showAddDeviceSheet) {
                DeviceEditorSheet(vault: vault, existingDevice: nil)
            }
            .sheet(item: $accountEditorMode) { mode in
                AccountEditorSheet(vault: vault, mode: mode) { accountID in
                    handleAccountMailRequest(for: accountID)
                }
            }
            .sheet(isPresented: $showMailBindingSheet) {
                MailBindingSetupSheet(
                    vault: vault,
                    isBlockingRotation: mailBindingIsBlocking,
                    onReadyToProceed: {
                        if let targetDevice = blockedTargetDeviceID {
                            blockedTargetDeviceID = nil
                            rotationDeviceID = targetDevice
                        } else if let targetAccount = blockedTargetAccountID {
                            blockedTargetAccountID = nil
                            handleAccountMailRequest(for: targetAccount)
                        }
                    }
                )
            }
            .sheet(
                isPresented: Binding(
                    get: { rotationDeviceID != nil },
                    set: { if !$0 { rotationDeviceID = nil } }
                )
            ) {
                if let id = rotationDeviceID {
                    PasscodeRotationSheet(vault: vault, deviceID: id) {
                        showGuidePage = true
                    }
                }
            }
            .sheet(isPresented: $showAccountMailComposer) {
                if let draft = activeAccountMailDraft {
                    SystemMailComposeSheet(draft: draft) { outcome in
                        showAccountMailComposer = false
                        switch outcome {
                        case .sent:
                            vault.completeAccountSplitBackupAndPurgeLocalPassword(
                                accountID: draft.entryID,
                                recipients: draft.recipients
                            )
                        case .savedDraft, .cancelled, .failed:
                            vault.showToast(L10n.tr("home.toast.account_mail_cancelled"))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Lockscreen Mode Content

    @ViewBuilder
    private var lockscreenModeContent: some View {
        if !vault.devicesWithPendingRotation.isEmpty {
            pendingAlertBanner
        }

        if !vault.devicesNeedingEmailBackup.isEmpty && vault.isMailBackupReady {
            unsentBackupBanner
        }

        if vault.devices.isEmpty {
            emptyDevicesState
        } else {
            VStack(spacing: 12) {
                ForEach(vault.devices) { device in
                    DeviceCardRow(
                        device: device,
                        isMailReady: vault.isMailBackupReady,
                        onChildUsed: {
                            vault.markChildUsedDevice(id: device.id)
                        },
                        onRotate: {
                            handleRotateRequest(for: device.id)
                        },
                        onOpenGuide: {
                            showGuidePage = true
                        },
                        vault: vault
                    )
                }
            }
        }
    }

    private func handleRotateRequest(for deviceID: UUID) {
        vault.refreshSystemMailAvailability()
        if vault.isMailBackupReady {
            rotationDeviceID = deviceID
        } else {
            blockedTargetAccountID = nil
            blockedTargetDeviceID = deviceID
            mailBindingIsBlocking = true
            showMailBindingSheet = true
        }
    }

    private func handleAccountMailRequest(for accountID: UUID) {
        vault.refreshSystemMailAvailability()
        guard vault.isMailBackupReady else {
            blockedTargetDeviceID = nil
            blockedTargetAccountID = accountID
            mailBindingIsBlocking = true
            showMailBindingSheet = true
            return
        }
        do {
            let draft = try vault.makeAccountSplitMailDraft(for: accountID)
            activeAccountMailDraft = draft
            showAccountMailComposer = true
        } catch {
            vault.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Prominent Mail Readiness Status Bar / Card

    @ViewBuilder
    private var mailReadinessStatusCard: some View {
        if vault.isMailBackupReady {
            // Slim, single-line status bar when everything is ready!
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.green)

                Text(L10n.tr("home.mail_ready"))
                    .font(.caption.bold())
                    .foregroundStyle(.green)

                Text("·")
                    .foregroundStyle(.secondary)

                Text(vault.preferences.activeRecipientEmails.joined(separator: L10n.tr("common.list_separator")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                Button {
                    blockedTargetDeviceID = nil
                    blockedTargetAccountID = nil
                    mailBindingIsBlocking = false
                    showMailBindingSheet = true
                } label: {
                    Text(vault.preferences.activeRecipientEmails.count < 2 ? L10n.tr("common.add_or_manage") : L10n.tr("common.manage"))
                        .font(.caption2.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .tint(.green)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color.green.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.green.opacity(0.28), lineWidth: 1)
            )
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(.red)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(vault.missingMailBannerTitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(.red)
                        Text(
                            vault.isSystemMailConfigured
                                ? L10n.tr("home.mail_need_recipient_sub")
                                : L10n.tr("home.mail_need_both_sub")
                        )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(spacing: 6) {
                    mailCheckRow(
                        title: L10n.tr("home.check.icloud"),
                        isReady: vault.isSystemMailConfigured,
                        readyLabel: L10n.tr("mail_setup.chip.enabled"),
                        pendingLabel: L10n.tr("home.check.icloud_pending")
                    )
                    mailCheckRow(
                        title: L10n.tr("home.check.recipient"),
                        isReady: vault.hasConfiguredRecipientEmail,
                        readyLabel: vault.preferences.activeRecipientEmails.joined(separator: L10n.tr("common.list_separator")),
                        pendingLabel: L10n.tr("mail_setup.chip.unbound")
                    )
                }
                .padding(10)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                HStack(spacing: 10) {
                    Button {
                        blockedTargetDeviceID = nil
                        blockedTargetAccountID = nil
                        mailBindingIsBlocking = true
                        showMailBindingSheet = true
                    } label: {
                        Label(vault.missingMailPrimaryButtonTitle, systemImage: vault.missingMailActionIcon)
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)

                    Button {
                        _ = vault.rebindAndRefreshSystemMail()
                        if vault.isMailBackupReady {
                            vault.showToast(L10n.tr("home.toast.mail_ready"))
                        } else {
                            vault.showToast(L10n.tr("home.toast.mail_incomplete"))
                        }
                    } label: {
                        Label(L10n.tr("common.refresh"), systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.medium))
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(14)
            .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.red.opacity(0.35), lineWidth: 1.2)
            )
        }
    }

    private func mailCheckRow(title: String, isReady: Bool, readyLabel: String, pendingLabel: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isReady ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(isReady ? .green : .red)
                .font(.subheadline)
            Text(title)
                .font(.caption.weight(.medium))
            Spacer()
            Text(isReady ? readyLabel : pendingLabel)
                .font(.caption2.bold())
                .foregroundStyle(isReady ? .green : .red)
                .lineLimit(1)
        }
    }

    // MARK: - Home Guide & Zero-Network Proof Entry Cards

    private var homeGuideEntryCard: some View {
        HStack(spacing: 10) {
            Button {
                showGuidePage = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "book.pages.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("home.guide.title"))
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                        Text(L10n.tr("home.guide.sub"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.blue.opacity(0.22), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                showSecurityProofPage = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "wifi.slash")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.green.gradient, in: RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("home.proof.title"))
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                        Text(L10n.tr("home.proof.sub"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.green.opacity(0.24), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Status Banners

    private var pendingAlertBanner: some View {
        let first = vault.devicesWithPendingRotation.first!
        return Button {
            rotationDeviceID = first.id
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("home.pending_banner.title_fmt", vault.devicesWithPendingRotation.count))
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(L10n.tr("home.pending_banner.sub_fmt", first.name))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
            }
            .padding(14)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private var unsentBackupBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "paperplane.circle.fill")
                .foregroundStyle(.indigo)
            Text(L10n.tr("home.unsent_banner_fmt", vault.devicesNeedingEmailBackup.count))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(12)
        .background(Color.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Empty State

    private var emptyDevicesState: some View {
        VStack(spacing: 16) {
            Image(systemName: "ipad.and.iphone")
                .font(.system(size: 52))
                .foregroundStyle(.blue)
                .padding(.top, 12)

            Text(L10n.tr("home.empty.title"))
                .font(.title3.bold())

            Text(L10n.tr("home.empty.desc"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            Button {
                showAddDeviceSheet = true
            } label: {
                Label(L10n.tr("home.empty.add_btn"), systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)

            Button {
                showGuidePage = true
            } label: {
                Label(L10n.tr("home.empty.guide_btn"), systemImage: "book.pages")
                    .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct DeviceCardRow: View {
    let device: ManagedDevice
    let isMailReady: Bool
    let onChildUsed: () -> Void
    let onRotate: () -> Void
    let onOpenGuide: () -> Void
    @Bindable var vault: VaultViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink {
                DeviceDetailView(vault: vault, deviceID: device.id, onOpenGuide: onOpenGuide)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: device.kind.sfSymbol)
                        .font(.title2)
                        .foregroundStyle(.blue)
                        .frame(width: 44, height: 44)
                        .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(device.name)
                                .font(.headline)
                                .foregroundStyle(.primary)

                            if !device.ownerLabel.isEmpty {
                                Text(device.ownerLabel)
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(spacing: 8) {
                            if let days = device.daysSinceLastChange() {
                                Text(days == 0 ? L10n.tr("card.updated_today") : L10n.tr("card.updated_days_ago_fmt", days))
                            } else {
                                Text(L10n.tr("card.no_passcode"))
                            }
                            Text("·")
                            Text(device.reminderSummary)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    statusBadge
                }
            }
            .buttonStyle(.plain)

            if let urgent = device.urgentRotationNote {
                Label(urgent, systemImage: "figure.and.child.holdinghands")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            HStack(spacing: 10) {
                Button(action: onChildUsed) {
                    Label(L10n.tr("card.child_used_btn"), systemImage: "figure.and.child.holdinghands")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.orange)

                Button(action: onRotate) {
                    if !isMailReady && device.pendingEntry == nil {
                        Label(vault.missingMailShortButtonTitle, systemImage: vault.missingMailActionIcon)
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    } else {
                        Label(
                            device.pendingEntry == nil ? L10n.tr("card.rotate_btn") : L10n.tr("card.continue_pending_btn"),
                            systemImage: device.pendingEntry == nil ? "key.fill" : "checkmark.circle.fill"
                        )
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(!isMailReady && device.pendingEntry == nil ? .gray : (device.pendingEntry == nil ? .blue : .orange))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var statusBadge: some View {
        if device.pendingEntry != nil {
            badge(L10n.tr("card.badge.pending"), color: .orange)
        } else if device.isRotationDue() {
            badge(L10n.tr("card.badge.due"), color: .red)
        } else if device.needsEmailBackup {
            badge(L10n.tr("card.badge.unsent"), color: .indigo)
        } else if device.currentEntry != nil {
            badge(L10n.tr("card.badge.archived"), color: .green)
        } else {
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
    }
}
