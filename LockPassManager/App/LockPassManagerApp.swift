import SwiftUI

@main
struct LockPassManagerApp: App {
    @State private var vault = VaultViewModel()
    @State private var lockManager = AppLockManager()

    var body: some Scene {
        WindowGroup {
            RootView(vault: vault, lockManager: lockManager)
        }
    }
}
