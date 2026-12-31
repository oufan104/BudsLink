import SwiftUI
import AVFoundation

@main
struct BudsLinkApp: App {
    @StateObject private var ble = BudsBLEManager.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 强制使用 .ambient + .mixWithOthers，彻底避免顶部宣传片抢占音频焦点暂停背景音乐
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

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
