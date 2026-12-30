import MessageUI
import SwiftUI

public enum MailComposeOutcome {
    case sent
    case savedDraft
    case cancelled
    case failed(Error?)
}

struct SystemMailComposeSheet: UIViewControllerRepresentable {
    let draft: MailBackupDraft
    let onFinish: (MailComposeOutcome) -> Void

    static var canSendMail: Bool {
        MFMailComposeViewController.canSendMail()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients(draft.recipients)
        controller.setSubject(draft.subject)
        controller.setMessageBody(draft.body, isHTML: false)
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onFinish: (MailComposeOutcome) -> Void

        init(onFinish: @escaping (MailComposeOutcome) -> Void) {
            self.onFinish = onFinish
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            switch result {
            case .sent:
                onFinish(.sent)
            case .saved:
                onFinish(.savedDraft)
            case .cancelled:
                onFinish(.cancelled)
            case .failed:
                onFinish(.failed(error))
            @unknown default:
                onFinish(.cancelled)
            }
        }
    }
}

/// Shown when the device does not have Apple's built-in Mail app configured
/// (or when the user chooses share/copy fallback).
struct MailBackupFallbackSheet: View {
    let draft: MailBackupDraft
    let clipboardSeconds: Int
    let onMarkBackedUp: () -> Void
    let onOpenGuide: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var copiedNotice: Bool = false
    @State private var showJumpConfirmSheet: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "envelope.badge.shield.half.filled")
                            .font(.title2)
                            .foregroundStyle(.orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr("mail_fallback.banner_title"))
                                .font(.headline)
                            Text(L10n.tr("mail_fallback.banner_desc"))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.tr("mail_fallback.preview_header"))
                            .font(.subheadline.bold())
                            .foregroundStyle(.secondary)

                        if !draft.recipients.isEmpty {
                            Text(L10n.tr("mail_fallback.recipients_fmt", draft.recipients.joined(separator: L10n.tr("common.list_separator"))))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Text(draft.subject)
                            .font(.subheadline.bold())

                        Divider()

                        Text(draft.body)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                    VStack(spacing: 12) {
                        ShareLink(item: draft.shareableText, subject: Text(draft.subject)) {
                            Label(L10n.tr("mail_fallback.share_btn"), systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            ClipboardService.copySensitive(draft.shareableText, expirationSeconds: clipboardSeconds)
                            copiedNotice = true
                        } label: {
                            Label(
                                copiedNotice ? L10n.tr("mail_fallback.copied_fmt", clipboardSeconds) : L10n.tr("mail_fallback.copy_btn"),
                                systemImage: copiedNotice ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            onMarkBackedUp()
                            dismiss()
                        } label: {
                            Label(L10n.tr("mail_fallback.mark_done_btn"), systemImage: "checkmark.seal.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.bordered)
                        .tint(.green)

                        Button {
                            showJumpConfirmSheet = true
                        } label: {
                            Label(L10n.tr("mail_fallback.open_settings_btn"), systemImage: "gearshape.fill")
                                .font(.footnote.weight(.semibold))
                        }
                        .padding(.top, 4)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.tr("mail_fallback.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("mail_fallback.later")) { dismiss() }
                }
            }
            .sheet(isPresented: $showJumpConfirmSheet) {
                ICloudSettingsConfirmSheet {
                    iCloudMailSettingsLauncher.openiOSSettings()
                }
            }
        }
    }
}
