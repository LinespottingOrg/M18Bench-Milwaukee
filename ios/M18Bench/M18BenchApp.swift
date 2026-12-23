import SwiftUI

@main
struct M18BenchApp: App {
    @StateObject private var store = PackStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
