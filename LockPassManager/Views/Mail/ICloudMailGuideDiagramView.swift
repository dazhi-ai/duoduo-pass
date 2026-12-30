import SwiftUI

/// Native, localized 4-step visual path diagram for enabling free iCloud Mail in iOS Settings.
/// Automatically adapts to all 5 supported languages (zh-Hans, en, fr, ko, ja) and Dark Mode.
struct ICloudMailGuideDiagramView: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                stepTile(
                    num: "1",
                    icon: "chevron.backward.2",
                    iconColor: .blue,
                    title: L10n.tr("icloud.diagram.step1.title"),
                    subtitle: L10n.tr("icloud.diagram.step1.sub")
                )
                arrowIcon
                stepTile(
                    num: "2",
                    icon: "person.crop.circle.fill",
                    iconColor: .indigo,
                    title: L10n.tr("icloud.diagram.step2.title"),
                    subtitle: L10n.tr("icloud.diagram.step2.sub")
                )
            }

            HStack(spacing: 6) {
                stepTile(
                    num: "3",
                    icon: "icloud.fill",
                    iconColor: .cyan,
                    title: L10n.tr("icloud.diagram.step3.title"),
                    subtitle: L10n.tr("icloud.diagram.step3.sub")
                )
                arrowIcon
                stepTile(
                    num: "4",
                    icon: "switch.2",
                    iconColor: .green,
                    title: L10n.tr("icloud.diagram.step4.title"),
                    subtitle: L10n.tr("icloud.diagram.step4.sub"),
                    highlight: true
                )
            }
        }
        .padding(10)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var arrowIcon: some View {
        Image(systemName: "arrow.right")
            .font(.caption.bold())
            .foregroundStyle(.secondary)
    }

    private func stepTile(
        num: String,
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        highlight: Bool = false
    ) -> some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                Text(num)
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .frame(width: 17, height: 17)
                    .background(highlight ? Color.green : Color.blue, in: Circle())
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(iconColor)
            }

            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(highlight ? .green : .secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 78)
        .background(
            (highlight ? Color.green.opacity(0.10) : Color(.secondarySystemGroupedBackground)),
            in: RoundedRectangle(cornerRadius: 11)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(highlight ? Color.green.opacity(0.35) : Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }
}
