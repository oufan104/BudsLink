import SwiftUI

@main
struct BudsLinkApp: App {
    @StateObject private var ble = BudsBLEManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ble)
                .preferredColorScheme(.dark)
        }
    }
}
