import SwiftUI

struct RootView: View {
    @Bindable var vault: VaultViewModel
    @Bindable var lockManager: AppLockManager

    @Environment(\.scenePhase) private var scenePhase
    @State private var showPrivacyOverlay: Bool = false

    var body: some View {
        ZStack {
            if !lockManager.hasMasterPin {
                MasterPinSetupView(lockManager: lockManager, vault: vault)
            } else if !lockManager.isUnlocked {
                AppLockView(
                    lockManager: lockManager,
                    biometricsEnabled: vault.preferences.useBiometrics
                )
            } else {
                MainTabView(vault: vault, lockManager: lockManager)
            }

            if showPrivacyOverlay && lockManager.hasMasterPin {
                PrivacyBlurOverlay()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.16), value: showPrivacyOverlay)
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                showPrivacyOverlay = false
                vault.refreshSystemMailAvailability()
            case .inactive:
                // Immediately blur screen in app switcher to prevent peeking
                if lockManager.hasMasterPin {
                    showPrivacyOverlay = true
                }
            case .background:
                if lockManager.hasMasterPin {
                    showPrivacyOverlay = true
                    if vault.preferences.lockImmediatelyOnBackground {
                        lockManager.lock()
                    }
                }
            @unknown default:
                break
            }
        }
    }
}
