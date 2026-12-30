import Combine
import SwiftUI

struct AppLockView: View {
    @Bindable var lockManager: AppLockManager
    let biometricsEnabled: Bool

    @State private var enteredPin: String = ""
    @State private var now: Date = Date()
    @State private var didAttemptAutoBiometrics: Bool = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var canUseBiometrics: Bool {
        biometricsEnabled && lockManager.availableBiometry != .none && !lockManager.isLockedOut(now: now)
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 20)

            VStack(spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.blue)

                Text(L10n.tr("app.name"))
                    .font(.title2.bold())

                Text(L10n.tr("lock.subtitle"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            PinDotsRow(count: enteredPin.count, total: 6)
                .padding(.vertical, 8)

            if lockManager.isLockedOut(now: now) {
                Label(
                    L10n.tr("lock.cooldown_badge_fmt", lockManager.remainingLockoutSeconds(now: now)),
                    systemImage: "hourglass"
                )
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.1), in: Capsule())
            } else if let error = lockManager.lastErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            } else {
                Text(L10n.tr("lock.no_system_fallback_hint"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            NumericPinKeypad(
                onDigit: { handleDigit($0) },
                onDelete: { handleDelete() },
                leftAccessoryIcon: canUseBiometrics ? lockManager.availableBiometry.sfSymbol : nil,
                leftAccessoryLabel: canUseBiometrics ? lockManager.availableBiometry.displayName : nil,
                onLeftAccessory: canUseBiometrics ? { triggerBiometrics() } : nil
            )
            .disabled(lockManager.isLockedOut(now: now))
            .opacity(lockManager.isLockedOut(now: now) ? 0.45 : 1)

            if canUseBiometrics {
                Button(action: triggerBiometrics) {
                    Label(L10n.tr("lock.unlock_with_fmt", lockManager.availableBiometry.displayName), systemImage: lockManager.availableBiometry.sfSymbol)
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .disabled(lockManager.isAuthenticatingBiometrics)
            }

            Spacer(minLength: 20)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onReceive(timer) { tick in
            now = tick
        }
        .task {
            guard !didAttemptAutoBiometrics, canUseBiometrics else { return }
            didAttemptAutoBiometrics = true
            _ = await lockManager.authenticateWithBiometrics()
        }
    }

    private func handleDigit(_ digit: String) {
        guard !lockManager.isLockedOut(now: now), enteredPin.count < 6 else { return }
        enteredPin.append(digit)
        if enteredPin.count == 6 {
            let result = lockManager.verifyMasterPin(enteredPin, now: Date())
            switch result {
            case .success:
                enteredPin = ""
            case .incorrect, .lockedOut:
                enteredPin = ""
                now = Date()
            }
        }
    }

    private func handleDelete() {
        guard !enteredPin.isEmpty else { return }
        enteredPin.removeLast()
    }

    private func triggerBiometrics() {
        Task {
            _ = await lockManager.authenticateWithBiometrics()
        }
    }
}
