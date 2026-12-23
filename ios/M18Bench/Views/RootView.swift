import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: PackStore

    var body: some View {
        TabView {
            NavigationStack { BenchView() }
                .tabItem { Label("Bench", systemImage: "waveform.path.ecg") }
            NavigationStack { PacksView() }
                .tabItem { Label("Packs", systemImage: "battery.100") }
            NavigationStack { LogsView() }
                .tabItem { Label("Logs", systemImage: "chart.xyaxis.line") }
            NavigationStack { AboutView() }
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .tint(BenchTheme.accent)
        .background(BenchTheme.bg.ignoresSafeArea())
    }
}
