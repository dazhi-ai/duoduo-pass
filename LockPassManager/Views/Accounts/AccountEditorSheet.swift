import SwiftUI

enum AccountEditorMode: Identifiable {
    case create
    case editMetadata(AccountRecord)
    case rotatePassword(AccountRecord)

    var id: String {
        switch self {
        case .create: return "create"
        case .editMetadata(let r): return "edit-\(r.id.uuidString)"
        case .rotatePassword(let r): return "rotate-\(r.id.uuidString)"
        }
    }
}

struct AccountEditorSheet: View {
    @Bindable var vault: VaultViewModel
    let mode: AccountEditorMode
    let onSavedReadyToSendMail: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var platformName: String = ""
    @State private var accountIdentifier: String = ""
    @State private var password: String = ""
    @State private var note: String = ""
    @State private var passwordLength: Int = 12
    @State private var includeSymbols: Bool = true
    @State private var showPasswordPlain: Bool = true
    @State private var copiedPassword: Bool = false
    @State private var errorMessage: String?

    private var quickPlatforms: [String] {
        [
            L10n.tr("acct_editor.quick.bank"),
            L10n.tr("acct_editor.quick.chat"),
            L10n.tr("acct_editor.quick.shop"),
            L10n.tr("acct_editor.quick.edu"),
            L10n.tr("acct_editor.quick.mail"),
            L10n.tr("acct_editor.quick.work")
        ]
    }
    private let lengthOptions = [8, 12, 16]

    private var navigationTitleText: String {
        switch mode {
        case .create: return L10n.tr("acct_editor.title.create")
        case .editMetadata: return L10n.tr("acct_editor.title.edit")
        case .rotatePassword(let r): return L10n.tr("acct_editor.title.rotate_fmt", r.recordCode)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if case .rotatePassword(let record) = mode {
                    Section(L10n.tr("acct_editor.sec.target")) {
                        HStack {
                            Text(L10n.tr("acct_editor.label.record_id"))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(record.recordCode)
                                .font(.system(.body, design: .monospaced).bold())
                                .foregroundStyle(.blue)
                        }
                        HStack {
                            Text(L10n.tr("acct_editor.label.platform"))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(record.platformName).bold()
                        }
                        HStack {
                            Text(L10n.tr("acct_editor.label.masked_acct"))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(record.maskedAccount).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Section(L10n.tr("acct_editor.sec.platform")) {
                        TextField(L10n.tr("acct_editor.platform_placeholder"), text: $platformName)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickPlatforms, id: \.self) { chip in
                                    Button(chip) {
                                        if platformName.isEmpty { platformName = chip }
                                    }
                                    .font(.caption)
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    Section {
                        TextField(L10n.tr("acct_editor.account_placeholder"), text: $accountIdentifier)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } header: {
                        Text(L10n.tr("acct_editor.sec.account"))
                    } footer: {
                        if !accountIdentifier.isEmpty {
                            Text(L10n.tr("acct_editor.mask_preview_fmt", AccountIdentifierMasker.mask(accountIdentifier)))
                        }
                    }
                }

                if case .editMetadata = mode {
                    // Metadata edit does not modify password
                } else {
                    Section {
                        HStack(spacing: 8) {
                            if showPasswordPlain {
                                TextField(L10n.tr("acct_editor.pw_placeholder"), text: $password)
                                    .font(.system(.body, design: .monospaced))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            } else {
                                SecureField(L10n.tr("acct_editor.pw_placeholder"), text: $password)
                                    .font(.system(.body, design: .monospaced))
                            }

                            Button {
                                showPasswordPlain.toggle()
                            } label: {
                                Image(systemName: showPasswordPlain ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }

                        // Generate + Copy side-by-side so users can copy a complex password straight into registration!
                        HStack(spacing: 10) {
                            Button {
                                password = vault.generateStrongAccountPassword(
                                    length: passwordLength,
                                    includeSymbols: includeSymbols
                                )
                                copiedPassword = false
                            } label: {
                                Label(L10n.tr("acct_editor.gen_btn"), systemImage: "wand.and.stars")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)

                            Button {
                                copyGeneratedPassword()
                            } label: {
                                Label(
                                    copiedPassword ? L10n.tr("common.copied") : L10n.tr("acct_editor.copy_pw_btn"),
                                    systemImage: copiedPassword ? "checkmark" : "doc.on.doc"
                                )
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.bordered)
                            .tint(copiedPassword ? .green : .blue)
                            .disabled(password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }

                        // Compact password generator controls
                        HStack {
                            Text(L10n.tr("acct_editor.length_label"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker(L10n.tr("acct_editor.length_label"), selection: $passwordLength) {
                                ForEach(lengthOptions, id: \.self) { len in
                                    Text(L10n.tr("acct_editor.length_unit_fmt", len)).tag(len)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 190)
                            .onChange(of: passwordLength) { _, _ in
                                if !password.isEmpty {
                                    password = vault.generateStrongAccountPassword(
                                        length: passwordLength,
                                        includeSymbols: includeSymbols
                                    )
                                    copiedPassword = false
                                }
                            }
                        }

                        Toggle(L10n.tr("acct_editor.symbols_toggle"), isOn: $includeSymbols)
                            .font(.subheadline)
                            .onChange(of: includeSymbols) { _, _ in
                                if !password.isEmpty {
                                    password = vault.generateStrongAccountPassword(
                                        length: passwordLength,
                                        includeSymbols: includeSymbols
                                    )
                                    copiedPassword = false
                                }
                            }
                    } header: {
                        Text(isRotateMode ? L10n.tr("acct_editor.sec.pw_rotate") : L10n.tr("acct_editor.sec.pw_create"))
                    } footer: {
                        Text(L10n.tr("acct_editor.pw_footer"))
                    }
                }

                if !isRotateMode {
                    Section(L10n.tr("acct_editor.sec.note")) {
                        TextField(L10n.tr("acct_editor.note_placeholder"), text: $note)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmButtonTitle) { submit() }
                        .bold()
                }
            }
            .onAppear {
                prefillIfNeeded()
            }
        }
    }

    private var isRotateMode: Bool {
        if case .rotatePassword = mode { return true }
        return false
    }

    private var confirmButtonTitle: String {
        switch mode {
        case .create: return L10n.tr("acct_editor.confirm.create")
        case .editMetadata: return L10n.tr("common.save")
        case .rotatePassword: return L10n.tr("acct_editor.confirm.rotate")
        }
    }

    private func prefillIfNeeded() {
        switch mode {
        case .create:
            if password.isEmpty {
                password = vault.generateStrongAccountPassword(
                    length: passwordLength,
                    includeSymbols: includeSymbols
                )
            }
        case .editMetadata(let record):
            platformName = record.platformName
            accountIdentifier = record.accountIdentifier
            note = record.note
        case .rotatePassword:
            if password.isEmpty {
                password = vault.generateStrongAccountPassword(
                    length: passwordLength,
                    includeSymbols: includeSymbols
                )
            }
        }
    }

    private func copyGeneratedPassword() {
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        ClipboardService.copySensitive(trimmed, expirationSeconds: vault.preferences.autoClearClipboardSeconds)
        copiedPassword = true
        vault.showToast(L10n.tr("acct_editor.toast.copied_pw_fmt", vault.preferences.autoClearClipboardSeconds))
        Task {
            try? await Task.sleep(for: .seconds(2))
            copiedPassword = false
        }
    }

    private func submit() {
        errorMessage = nil
        do {
            switch mode {
            case .create:
                let created = try vault.addAccountRecord(
                    platformName: platformName,
                    accountIdentifier: accountIdentifier,
                    password: password,
                    note: note
                )
                dismiss()
                onSavedReadyToSendMail(created.id)
            case .editMetadata(let record):
                try vault.updateAccountMetadata(
                    id: record.id,
                    platformName: platformName,
                    accountIdentifier: accountIdentifier,
                    note: note
                )
                dismiss()
            case .rotatePassword(let record):
                try vault.stageNewPasswordForAccount(id: record.id, newPassword: password)
                dismiss()
                onSavedReadyToSendMail(record.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
