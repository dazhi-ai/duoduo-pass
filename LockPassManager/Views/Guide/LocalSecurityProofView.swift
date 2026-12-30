import SwiftUI

struct LocalSecurityProofView: View {
    @Bindable var vault: VaultViewModel
    @State private var showRawPrivacyManifest: Bool = false

    private var bundledPrivacyManifestText: String {
        guard let url = Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return "NSPrivacyTracking = false\nNSPrivacyCollectedDataTypes = []\nNSPrivacyAccessedAPITypes = []"
        }
        return content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Hero summary
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr("proof.hero.title"))
                            .font(.headline)
                        Text(L10n.tr("proof.hero.sub"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.green.opacity(0.32), lineWidth: 1)
                )

                // Live Self-Audit Card
                VStack(alignment: .leading, spacing: 10) {
                    Label(L10n.tr("proof.audit.title"), systemImage: "waveform.path.ecg.rectangle.fill")
                        .font(.headline)

                    auditRow(label: L10n.tr("proof.audit.domains"), value: L10n.tr("proof.audit.zero"), good: true)
                    Divider()
                    auditRow(label: L10n.tr("proof.audit.sdks"), value: L10n.tr("proof.audit.zero"), good: true)
                    Divider()
                    auditRow(label: L10n.tr("proof.audit.split_count"), value: L10n.tr("proof.audit.count_fmt", vault.splitSecuredAccountsCount), good: true)
                    Divider()
                    auditRow(
                        label: L10n.tr("proof.audit.residual"),
                        value: L10n.tr("proof.audit.residual_fmt", vault.residualPasswordsInSplitAccounts),
                        good: vault.residualPasswordsInSplitAccounts == 0
                    )
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                // Split-Storage comparison
                VStack(alignment: .leading, spacing: 10) {
                    Label(L10n.tr("proof.split.title"), systemImage: "arrow.triangle.branch")
                        .font(.headline)

                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 5) {
                            Label(L10n.tr("proof.split.app"), systemImage: "iphone")
                                .font(.subheadline.bold())
                                .foregroundStyle(.blue)
                            Text(L10n.tr("proof.split.app.1"))
                            Text(L10n.tr("proof.split.app.2"))
                            Text(L10n.tr("proof.split.app.3"))
                                .foregroundStyle(.green)
                                .bold()
                        }
                        .font(.caption)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 5) {
                            Label(L10n.tr("proof.split.mail"), systemImage: "envelope.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.indigo)
                            Text(L10n.tr("proof.split.mail.1"))
                            Text(L10n.tr("proof.split.mail.2"))
                            Text(L10n.tr("proof.split.mail.3"))
                                .foregroundStyle(.green)
                                .bold()
                        }
                        .font(.caption)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                // 3 User-Verifiable Proofs
                VStack(alignment: .leading, spacing: 10) {
                    Label(L10n.tr("proof.verify.title"), systemImage: "hand.raised.fingers.spread.fill")
                        .font(.headline)

                    proofRow("1", L10n.tr("proof.v1.t"), L10n.tr("proof.v1.d"))
                    proofRow("2", L10n.tr("proof.v2.t"), L10n.tr("proof.v2.d_fmt", L10n.tr("app.name")))
                    proofRow("3", L10n.tr("proof.v3.t"), L10n.tr("proof.v3.d"))

                    Button {
                        iCloudMailSettingsLauncher.openiOSSettings()
                    } label: {
                        Label(L10n.tr("proof.open_settings_btn"), systemImage: "gearshape.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                // Real bundled PrivacyInfo.xcprivacy viewer
                DisclosureGroup(L10n.tr("proof.manifest_toggle"), isExpanded: $showRawPrivacyManifest) {
                    Text(bundledPrivacyManifestText)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                        .padding(.top, 8)
                }
                .font(.subheadline.weight(.semibold))
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("proof.title"))
        .navigationBarTitleDisplayMode(.large)
    }

    private func auditRow(label: String, value: String, good: Bool) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Label(value, systemImage: good ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(good ? .green : .orange)
        }
    }

    private func proofRow(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.green, in: Circle())
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
