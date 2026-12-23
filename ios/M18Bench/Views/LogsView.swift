import SwiftUI

struct LogsView: View {
    @EnvironmentObject private var store: PackStore
    @State private var selectedLogId: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let pack = store.selected {
                    BenchCard {
                        Text("HEALTH HISTORY")
                            .font(.caption)
                            .tracking(1.2)
                            .foregroundStyle(BenchTheme.muted)
                        Text(pack.name)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(BenchTheme.text)
                        ForEach(pack.readings) { reading in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(reading.verdict.label)
                                        .foregroundStyle(BenchTheme.verdictColor(reading.verdict))
                                    Text(reading.atLabel)
                                        .font(.caption)
                                        .foregroundStyle(BenchTheme.muted)
                                }
                                Spacer()
                                Text(reading.packV.map { String(format: "%.2f V", $0) } ?? "—")
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundStyle(BenchTheme.text)
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    BenchCard {
                        Text("DISCHARGE / CHARGE BENCH")
                            .font(.caption)
                            .tracking(1.2)
                            .foregroundStyle(BenchTheme.muted)
                        if pack.benchLogs.isEmpty {
                            Text("No bench log on this pack yet. Sample packs include a discharge trace.")
                                .font(.footnote)
                                .foregroundStyle(BenchTheme.muted)
                        } else {
                            Picker("Log", selection: Binding(
                                get: { selectedLogId ?? pack.benchLogs.first?.id ?? "" },
                                set: { selectedLogId = $0 }
                            )) {
                                ForEach(pack.benchLogs) { log in
                                    Text("\(log.kind.capitalized) · \(log.title)").tag(log.id)
                                }
                            }
                            .pickerStyle(.menu)
                            if let log = pack.benchLogs.first(where: { $0.id == (selectedLogId ?? pack.benchLogs.first?.id) }) {
                                logChart(log)
                                ForEach(log.samples) { sample in
                                    HStack {
                                        Text(String(format: "%4.0fs", sample.tSec))
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(BenchTheme.muted)
                                        Spacer()
                                        Text(String(format: "%.2f V", sample.packV))
                                            .font(.system(.caption, design: .monospaced))
                                        Text(String(format: "%.1f A", sample.currentA))
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(BenchTheme.muted)
                                    }
                                    .foregroundStyle(BenchTheme.text)
                                }
                            }
                        }
                    }
                } else {
                    BenchCard {
                        Text("Select a pack to see its health history and bench logs.")
                            .foregroundStyle(BenchTheme.muted)
                    }
                }
            }
            .padding(16)
        }
        .background(BenchTheme.bg.ignoresSafeArea())
        .navigationTitle("Logs")
    }

    private func logChart(_ log: BenchLog) -> some View {
        let volts = log.samples.map(\.packV)
        let minV = volts.min() ?? 0
        let maxV = max(volts.max() ?? 1, minV + 0.1)
        return GeometryReader { geo in
            Path { path in
                for (index, sample) in log.samples.enumerated() {
                    let x = geo.size.width * CGFloat(index) / CGFloat(max(log.samples.count - 1, 1))
                    let y = geo.size.height * (1 - CGFloat((sample.packV - minV) / (maxV - minV)))
                    if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(BenchTheme.accent, lineWidth: 2)
        }
        .frame(height: 120)
        .padding(.vertical, 8)
    }
}
