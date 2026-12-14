import SwiftUI

@main
struct BilliardsScorekeeperApp: App {
    @StateObject private var store = ScoreStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
