import SwiftUI

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BenchCard {
                    Text("M18 Bench")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(BenchTheme.text)
                    Text("Version 1.0.0 (1)")
                        .font(.subheadline)
                        .foregroundStyle(BenchTheme.muted)
                    Text("Native battery bench for M18 18V / 5S packs and other rechargeable packs: Li-Ion, LiFePO4, and NiMH, including 3S, 4S, 5S, 6S, 10S, and custom cell counts.")
                        .foregroundStyle(BenchTheme.text)
                        .padding(.top, 8)
                }
                BenchCard {
                    Text("UNOFFICIAL / INDEPENDENT TOOL")
                        .font(.caption)
                        .tracking(1.2)
                        .foregroundStyle(BenchTheme.accent)
                    Text("This app is unofficial. It is not affiliated with, endorsed by, or sponsored by Milwaukee Electric Tool or any battery manufacturer. Names of battery platforms are used only to describe pack types.")
                        .foregroundStyle(BenchTheme.text)
                    Text("Pack inventory, health scores, and logs stay on this device. The phone app does not open a USB-C serial adapter.")
                        .font(.footnote)
                        .foregroundStyle(BenchTheme.muted)
                }
                BenchCard {
                    Link("Privacy Policy", destination: URL(string: "https://linespotting.com/privacy-policy/")!)
                        .foregroundStyle(BenchTheme.accent)
                    Link("Apple Standard EULA", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        .foregroundStyle(BenchTheme.accent)
                }
            }
            .padding(16)
        }
        .background(BenchTheme.bg.ignoresSafeArea())
        .navigationTitle("About")
    }
}
