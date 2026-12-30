import SwiftUI

struct AccountVaultSectionView: View {
    @Bindable var vault: VaultViewModel
    let onRequestAdd: () -> Void
    let onRequestSendMail: (UUID) -> Void
    let onRequestEditMetadata: (AccountRecord) -> Void
    let onRequestRotatePassword: (AccountRecord) -> Void
    let onOpenSecurityProof: () -> Void

    @State private var searchText: String = ""
    @State private var revealedAccountIDs: Set<UUID> = []
    @State private var deleteTarget: AccountRecord?

    private var filteredAccounts: [AccountRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return vault.accounts }
        return vault.accounts.filter {
            $0.platformName.localizedCaseInsensitiveContains(query) ||
            $0.recordCode.localizedCaseInsensitiveContains(query) ||
            $0.note.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            // Concise architecture explainer badge
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.title3)
                    .foregroundStyle(.indigo)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("acct.arch.title"))
                        .font(.subheadline.bold())
                    Text(L10n.tr("acct.arch.desc"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.indigo.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))

            // Pending local password purge warning
            if !vault.accountsPendingPurge.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("acct.pending_warn.title_fmt", vault.accountsPendingPurge.count))
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                        Text(L10n.tr("acct.pending_warn.desc"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }

            if !vault.accounts.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(L10n.tr("acct.search_placeholder"), text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }

            if vault.accounts.isEmpty {
                emptyAccountsState
            } else if filteredAccounts.isEmpty {
                ContentUnavailableView(
                    L10n.tr("acct.search_empty.title"),
                    systemImage: "magnifyingglass",
                    description: Text(L10n.tr("acct.search_empty.desc"))
                )
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 12) {
                    ForEach(filteredAccounts) { record in
                        accountCard(record)
                    }
                }
            }
        }
        .alert(
            L10n.tr("acct.delete_title_fmt", deleteTarget?.platformName ?? ""),
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            )
        ) {
            Button(L10n.tr("common.cancel"), role: .cancel) { deleteTarget = nil }
            Button(L10n.tr("common.confirm_delete"), role: .destructive) {
                if let target = deleteTarget {
                    vault.deleteAccountRecord(id: target.id)
                }
                deleteTarget = nil
            }
        } message: {
            Text(L10n.tr("acct.delete_msg_fmt", deleteTarget?.recordCode ?? ""))
        }
    }

    private func accountCard(_ record: AccountRecord) -> some View {
        let isRevealed = revealedAccountIDs.contains(record.id)
        let isSecured = record.status == .splitSecured

        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: isSecured ? "checkmark.shield.fill" : "clock.badge.exclamationmark.fill")
                    .font(.title3)
                    .foregroundStyle(isSecured ? .green : .orange)
                    .frame(width: 38, height: 38)
                    .background((isSecured ? Color.green : Color.orange).opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(record.platformName)
                            .font(.headline)
                        Text(record.recordCode)
                            .font(.system(.caption, design: .monospaced).bold())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.12), in: Capsule())
                            .foregroundStyle(.blue)
                    }

                    Text(isSecured ? L10n.tr("acct.card.secured_fmt", record.revision) : L10n.tr("acct.card.pending_sub"))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(isSecured ? .green : .orange)
                }

                Spacer()

                Menu {
                    Button {
                        onRequestRotatePassword(record)
                    } label: {
                        Label(L10n.tr("acct.card.menu.rotate"), systemImage: "key.radiowaves.forward")
                    }
                    Button {
                        onRequestEditMetadata(record)
                    } label: {
                        Label(L10n.tr("acct.card.menu.edit"), systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        deleteTarget = record
                    } label: {
                        Label(L10n.tr("acct.card.menu.delete"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }

            // Account row (masked by default!)
            HStack(spacing: 8) {
                Text(L10n.tr("acct.card.account_label"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(isRevealed ? record.accountIdentifier : record.maskedAccount)
                    .font(.system(.subheadline, design: .monospaced).weight(.medium))
                    .lineLimit(1)

                Spacer()

                Button {
                    if isRevealed {
                        revealedAccountIDs.remove(record.id)
                    } else {
                        revealedAccountIDs.insert(record.id)
                    }
                } label: {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Button {
                    ClipboardService.copySensitive(
                        record.accountIdentifier,
                        expirationSeconds: vault.preferences.autoClearClipboardSeconds
                    )
                    vault.showToast(L10n.tr("acct.card.toast.copied_acct_fmt", vault.preferences.autoClearClipboardSeconds))
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            .padding(10)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

            if !record.note.isEmpty {
                Text(L10n.tr("rotate.s2.note_fmt", record.note))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Action buttons
            if !isSecured {
                Button {
                    onRequestSendMail(record.id)
                } label: {
                    Label(
                        vault.isMailBackupReady
                            ? L10n.tr("acct.card.send_and_purge")
                            : L10n.tr("acct.card.need_mail_fmt", vault.missingMailPrimaryButtonTitle),
                        systemImage: vault.isMailBackupReady ? "paperplane.fill" : vault.missingMailActionIcon
                    )
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(vault.isMailBackupReady ? .orange : .red)
            } else {
                HStack(spacing: 10) {
                    Button {
                        ClipboardService.copySensitive(
                            record.recordCode,
                            expirationSeconds: vault.preferences.autoClearClipboardSeconds
                        )
                        vault.showToast(L10n.tr("acct.card.toast.copied_id_fmt", record.recordCode))
                    } label: {
                        Label(L10n.tr("acct.card.copy_id_btn"), systemImage: "magnifyingglass")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)

                    Button {
                        onRequestRotatePassword(record)
                    } label: {
                        Label(L10n.tr("acct.card.rotate_btn"), systemImage: "key.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke((isSecured ? Color.green : Color.orange).opacity(0.25), lineWidth: 1)
        )
    }

    private var emptyAccountsState: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.badge.key.fill")
                .font(.system(size: 50))
                .foregroundStyle(.indigo)
                .padding(.top, 10)

            Text(L10n.tr("acct.empty.title"))
                .font(.title3.bold())

            Text(L10n.tr("acct.empty.desc"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            Button(action: onRequestAdd) {
                Label(L10n.tr("acct.empty.add_btn"), systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)

            Button(action: onOpenSecurityProof) {
                Label(L10n.tr("acct.empty.proof_btn"), systemImage: "checkmark.shield")
                    .font(.footnote.weight(.medium))
            }
            .buttonStyle(.bordered)
        }
        .padding(22)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }
}
