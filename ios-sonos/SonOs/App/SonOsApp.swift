import SwiftUI

@main
struct SonOsApp: App {
    @StateObject private var store = BrowserStore()
    @StateObject private var vpnManager = SonOsVPNManager()

    var body: some Scene {
        WindowGroup {
            BrowserRootView()
                .environmentObject(store)
                .environmentObject(vpnManager)
                .preferredColorScheme(store.settings.appearance.colorScheme)
                .onAppear {
                    store.restoreSessionIfNeeded()
                }
        }
    }
}
