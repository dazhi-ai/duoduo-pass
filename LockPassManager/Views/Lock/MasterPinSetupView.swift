import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MasterPinSetupView: View {
    @Bindable var lockManager: AppLockManager
    @Bindable var vault: VaultViewModel

    @State private var step: Int = 1 // 1 = enter current old lockscreen passcode, 2 = confirm
    @State private var firstPin: String = ""
    @State private var confirmPin: String = ""
    @State private var deviceName: String = MasterPinSetupView.defaultCurrentDeviceName()
    @State private var primaryEmail: String = ""
    @State private var useBiometrics: Bool = true
    @State private var errorText: String?

    private var activePin: String {
        step == 1 ? firstPin : confirmPin
    }

    private var currentDeviceKind: DeviceKind {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? .iPad : .iPhone
        #else
        .iPhone
        #endif
    }

    private static func defaultCurrentDeviceName() -> String {
        #if canImport(UIKit)
        return UIDevice.current.userInterfaceIdiom == .pad ? L10n.tr("device.default_my_ipad") : L10n.tr("device.default_my_iphone")
        #else
        return L10n.tr("device.default_my_iphone")
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(.blue)
                            .padding(.top, 8)

                        Text(L10n.tr("setup.welcome"))
                            .font(.title2.bold())

                        Text(L10n.tr("setup.subtitle"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    // Crystal-clear guidance explaining this IS the current old lockscreen passcode
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "info.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.blue)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.tr("setup.old_passcode.title"))
                                .font(.subheadline.bold())
                            Text(L10n.tr("setup.old_passcode.desc"))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))

                    VStack(spacing: 14) {
                        Text(step == 1 ? L10n.tr("setup.step1") : L10n.tr("setup.step2"))
                            .font(.headline)
                            .multilineTextAlignment(.center)

                        PinDotsRow(count: activePin.count, total: 6)
                            .padding(.vertical, 6)

                        if let errorText {
                            Text(errorText)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }

                        NumericPinKeypad(
                            onDigit: handleDigit,
                            onDelete: handleDelete
                        )
                        .frame(maxWidth: 320)

                        if step == 2 {
                            Button(L10n.tr("setup.reenter_btn")) {
                                step = 1
                                firstPin = ""
                                confirmPin = ""
                                errorText = nil
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(18)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))

                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.tr("setup.optional_header"))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)

                        TextField(L10n.tr("setup.device_name_placeholder"), text: $deviceName)
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                        TextField(L10n.tr("setup.email_placeholder"), text: $primaryEmail)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                        if lockManager.availableBiometry != .none {
                            Toggle(L10n.tr("setup.biometry_toggle_fmt", lockManager.availableBiometry.displayName), isOn: $useBiometrics)
                                .font(.subheadline)
                        }
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func handleDigit(_ digit: String) {
        errorText = nil
        if step == 1 {
            guard firstPin.count < 6 else { return }
            firstPin.append(digit)
            if firstPin.count == 6 {
                step = 2
            }
        } else {
            guard confirmPin.count < 6 else { return }
            confirmPin.append(digit)
            if confirmPin.count == 6 {
                finalizeSetup()
            }
        }
    }

    private func handleDelete() {
        errorText = nil
        if step == 1 {
            if !firstPin.isEmpty { firstPin.removeLast() }
        } else {
            if !confirmPin.isEmpty { confirmPin.removeLast() }
        }
    }

    private func finalizeSetup() {
        guard firstPin == confirmPin else {
            errorText = L10n.tr("setup.error.mismatch")
            confirmPin = ""
            return
        }

        let trimmedEmail = primaryEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedEmail.isEmpty && !AppPreferences.isValidEmailFormat(trimmedEmail) {
            errorText = L10n.tr("setup.error.email_invalid")
            confirmPin = ""
            return
        }

        do {
            var prefs = vault.preferences
            prefs.primaryRecipientEmail = trimmedEmail
            prefs.useBiometrics = useBiometrics
            vault.savePreferences(prefs)

            // Save the entered old lockscreen passcode as the first managed device's current passcode
            if vault.devices.isEmpty {
                let effectiveName = deviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? Self.defaultCurrentDeviceName()
                    : deviceName.trimmingCharacters(in: .whitespacesAndNewlines)
                _ = try vault.addDevice(
                    name: effectiveName,
                    ownerLabel: L10n.tr("device.default_owner"),
                    kind: currentDeviceKind,
                    policy: PasscodePolicy(format: .sixDigitNumeric),
                    reminderIntervalDays: 14,
                    reminderHour: 21,
                    reminderMinute: 30,
                    initialPasscode: firstPin
                )
            }

            try lockManager.setMasterPin(firstPin)
            vault.refreshSystemMailAvailability()
        } catch {
            errorText = error.localizedDescription
            confirmPin = ""
        }
    }
}

struct PinDotsRow: View {
    let count: Int
    let total: Int

    var body: some View {
        HStack(spacing: 16) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < count ? Color.accentColor : Color.secondary.opacity(0.25))
                    .frame(width: 15, height: 15)
                    .scaleEffect(index < count ? 1.08 : 1.0)
                    .animation(.easeOut(duration: 0.12), value: count)
            }
        }
    }
}

struct NumericPinKeypad: View {
    let onDigit: (String) -> Void
    let onDelete: () -> Void
    var leftAccessoryIcon: String?
    var leftAccessoryLabel: String?
    var onLeftAccessory: (() -> Void)?

    private let rows: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"]
    ]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 18) {
                    ForEach(row, id: \.self) { digit in
                        KeypadCircleButton(label: digit) {
                            onDigit(digit)
                        }
                    }
                }
            }

            HStack(spacing: 18) {
                if let icon = leftAccessoryIcon, let action = onLeftAccessory {
                    Button(action: action) {
                        VStack(spacing: 2) {
                            Image(systemName: icon)
                                .font(.title2)
                            if let label = leftAccessoryLabel {
                                Text(label)
                                    .font(.caption2)
                            }
                        }
                        .frame(width: 72, height: 72)
                        .foregroundStyle(.tint)
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 72, height: 72)
                }

                KeypadCircleButton(label: "0") {
                    onDigit("0")
                }

                Button(action: onDelete) {
                    Image(systemName: "delete.left")
                        .font(.title2)
                        .frame(width: 72, height: 72)
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("common.delete"))
            }
        }
    }
}

private struct KeypadCircleButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.title.weight(.medium))
                .frame(width: 72, height: 72)
                .background(Color(.tertiarySystemFill), in: Circle())
                .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
    }
}
