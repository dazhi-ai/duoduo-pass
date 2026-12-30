import SwiftUI

struct PrivacyBlurOverlay: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.tint)

                Text(L10n.tr("app.name"))
                    .font(.title3.bold())

                Text(L10n.tr("privacy_blur.subtitle"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }
}
