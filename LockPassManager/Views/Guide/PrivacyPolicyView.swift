import SwiftUI

/// Built-in 100% offline Privacy Policy & Terms view inside the app.
/// Automatically adapts to all 5 supported languages (zh-Hans, en, fr, ko, ja) with zero network access.
struct PrivacyPolicyView: View {
    private let supportEmail = "328087666@qq.com"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header card
                HStack(spacing: 12) {
                    Image(systemName: "doc.text.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                        .frame(width: 42, height: 42)
                        .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr("policy.hero.title"))
                            .font(.headline)
                        Text(L10n.tr("policy.hero.updated"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                policyCard(
                    icon: "wifi.slash",
                    color: .green,
                    title: L10n.tr("policy.s1.title"),
                    body: L10n.tr("policy.s1.body", L10n.tr("app.name"))
                )

                policyCard(
                    icon: "key.fill",
                    color: .blue,
                    title: L10n.tr("policy.s2.title"),
                    body: L10n.tr("policy.s2.body")
                )

                policyCard(
                    icon: "envelope.badge.shield.half.filled",
                    color: .indigo,
                    title: L10n.tr("policy.s3.title"),
                    body: L10n.tr("policy.s3.body")
                )

                policyCard(
                    icon: "faceid",
                    color: .orange,
                    title: L10n.tr("policy.s4.title"),
                    body: L10n.tr("policy.s4.body")
                )

                policyCard(
                    icon: "exclamationmark.bubble.fill",
                    color: .secondary,
                    title: L10n.tr("policy.s5.title"),
                    body: L10n.tr("policy.s5.body", supportEmail)
                )
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("policy.nav_title"))
        .navigationBarTitleDisplayMode(.large)
    }

    private func policyCard(icon: String, color: Color, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.subheadline.bold())
                .foregroundStyle(color == .secondary ? .primary : color)
            Text(body)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
