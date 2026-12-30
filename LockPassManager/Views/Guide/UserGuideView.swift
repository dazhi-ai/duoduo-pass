import SwiftUI

struct UserGuideView: View {
    @Bindable var vault: VaultViewModel
    @State private var showJumpConfirmSheet: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heroCard
                lockscreenSection
                accountSplitVaultSection
                mailSetupSection
                findAndSecuritySection
                faqSection
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("guide.title"))
        .navigationBarTitleDisplayMode(.large)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(L10n.tr("guide.hero.title_fmt", L10n.tr("app.name")), systemImage: "shield.lefthalf.filled.badge.checkmark")
                .font(.headline)
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 5) {
                Text(LocalizedStringKey(L10n.tr("guide.hero.b1")))
                Text(LocalizedStringKey(L10n.tr("guide.hero.b2")))
                Text(LocalizedStringKey(L10n.tr("guide.hero.b3")))
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var lockscreenSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: L10n.tr("guide.sec1.title"), icon: "ipad.and.iphone")

            GuideStepCard(stepNumber: 1, color: .red, title: L10n.tr("guide.s1.t"), detail: L10n.tr("guide.s1.d"))
            GuideStepCard(stepNumber: 2, color: .blue, title: L10n.tr("guide.s2.t"), detail: L10n.tr("guide.s2.d"))
            GuideStepCard(stepNumber: 3, color: .orange, title: L10n.tr("guide.s3.t"), detail: L10n.tr("guide.s3.d"))
            GuideStepCard(stepNumber: 4, color: .green, title: L10n.tr("guide.s4.t"), detail: L10n.tr("guide.s4.d"))
        }
    }

    private var accountSplitVaultSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: L10n.tr("guide.sec2.title"), icon: "person.badge.key.fill")

            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey(L10n.tr("guide.acct.1")))
                Text(LocalizedStringKey(L10n.tr("guide.acct.2")))
                Text(LocalizedStringKey(L10n.tr("guide.acct.3")))
                Text(LocalizedStringKey(L10n.tr("guide.acct.4")))

                NavigationLink {
                    LocalSecurityProofView(vault: vault)
                } label: {
                    Label(L10n.tr("guide.proof_link"), systemImage: "checkmark.shield.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .padding(.top, 4)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var mailSetupSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: L10n.tr("guide.sec3.title"), icon: "icloud.fill")

            VStack(alignment: .leading, spacing: 10) {
                Text(LocalizedStringKey(L10n.tr("guide.sec3.desc")))
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ICloudMailGuideDiagramView()

                Button {
                    showJumpConfirmSheet = true
                } label: {
                    Label(L10n.tr("guide.sec3.open_btn"), systemImage: "gearshape.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
        .sheet(isPresented: $showJumpConfirmSheet) {
            ICloudSettingsConfirmSheet {
                iCloudMailSettingsLauncher.openiOSSettings()
            }
        }
    }

    private var findAndSecuritySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: L10n.tr("guide.sec4.title"), icon: "lock.fill")

            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey(L10n.tr("guide.sec4.b1")))
                Text(LocalizedStringKey(L10n.tr("guide.sec4.b2")))
                Text(LocalizedStringKey(L10n.tr("guide.sec4.b3")))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: L10n.tr("guide.faq.title"), icon: "questionmark.circle.fill")

            VStack(spacing: 0) {
                FaqItem(question: L10n.tr("guide.faq.q1"), answer: L10n.tr("guide.faq.a1"))
                Divider().padding(.leading)
                FaqItem(question: L10n.tr("guide.faq.q2"), answer: L10n.tr("guide.faq.a2"))
                Divider().padding(.leading)
                FaqItem(question: L10n.tr("guide.faq.q3"), answer: L10n.tr("guide.faq.a3"))
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func sectionHeader(title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .padding(.horizontal, 4)
    }
}

private struct GuideStepCard: View {
    let stepNumber: Int
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(stepNumber)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(color, in: Circle())
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct FaqItem: View {
    let question: String
    let answer: String
    @State private var isExpanded: Bool = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            Text(answer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        } label: {
            Text(question)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
        }
        .padding(13)
    }
}
