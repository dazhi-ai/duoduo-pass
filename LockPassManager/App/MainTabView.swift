import SwiftUI

enum AppTab: Hashable {
    case lockscreen
    case accounts
    case settings
}

struct MainTabView: View {
    @Bindable var vault: VaultViewModel
    @Bindable var lockManager: AppLockManager

    @State private var selectedTab: AppTab = .lockscreen

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                DeviceListView(vault: vault, selectedTab: $selectedTab, mode: .lockscreen)
                    .tabItem {
                        Label(L10n.tr("tab.lockscreen"), systemImage: "ipad.and.iphone")
                    }
                    .tag(AppTab.lockscreen)

                DeviceListView(vault: vault, selectedTab: $selectedTab, mode: .accounts)
                    .tabItem {
                        Label(L10n.tr("tab.accounts"), systemImage: "person.badge.key.fill")
                    }
                    .tag(AppTab.accounts)

                SettingsView(vault: vault, lockManager: lockManager)
                    .tabItem {
                        Label(L10n.tr("tab.settings"), systemImage: "gearshape.fill")
                    }
                    .tag(AppTab.settings)
            }

            if let toast = vault.toastMessage {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.82), in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: toast) {
                        try? await Task.sleep(for: .seconds(2.8))
                        if vault.toastMessage == toast {
                            withAnimation {
                                vault.toastMessage = nil
                            }
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vault.toastMessage)
        .alert(
            L10n.tr("common.notice"),
            isPresented: Binding(
                get: { vault.errorMessage != nil },
                set: { if !$0 { vault.errorMessage = nil } }
            )
        ) {
            Button(L10n.tr("common.ok"), role: .cancel) {
                vault.errorMessage = nil
            }
        } message: {
            Text(vault.errorMessage ?? "")
        }
    }
}
