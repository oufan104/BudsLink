import SwiftUI

@main
struct BudsLinkApp: App {
    @StateObject private var ble = BudsBLEManager.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ble)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                if LiveActivityManager.isActive {
                    LiveActivityManager.startOrUpdate(with: ble.state)
                }
                if ble.bluetoothState == .poweredOn && !ble.state.isConnected {
                    ble.startDiscoveryAndConnect()
                }
            }
        }
    }
}
