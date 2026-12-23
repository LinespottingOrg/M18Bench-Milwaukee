import SwiftUI

struct BenchView: View {
    @EnvironmentObject private var store: PackStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                sampleRow
                if let pack = store.selected, let reading = pack.latest {
                    verdictCard(pack: pack, reading: reading)
                    identityCard(pack: pack, reading: reading)
                    BenchCard {
                        CellBalanceView(cellsMv: reading.cellsMv, chemistry: pack.chemistry)
                    }
                    metricsCard(pack: pack, reading: reading)
                } else {
                    BenchCard {
                        Text("No pack selected")
                            .foregroundStyle(BenchTheme.text)
                        Text("Add a pack or restore the sample library from Packs.")
                            .font(.subheadline)
                            .foregroundStyle(BenchTheme.muted)
                    }
                }
            }
            .padding(16)
        }
        .background(BenchTheme.bg.ignoresSafeArea())
        .navigationTitle("M18 Bench")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("M18 Bench").font(.headline).foregroundStyle(BenchTheme.text)
                    Text("Unofficial independent tool").font(.caption2).foregroundStyle(BenchTheme.muted)
                }
            }
        }
    }

    private var header: some View {
        Text("Sample packs are on this phone until you add your own readings. Live USB-C reads stay on the desktop bench.")
            .font(.footnote)
            .foregroundStyle(BenchTheme.muted)
    }

    private var sampleRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.packs) { pack in
                    Button {
                        store.select(pack.id)
                    } label: {
                        Text(pack.name)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(store.selected?.id == pack.id ? BenchTheme.accent.opacity(0.2) : BenchTheme.surface)
                            .overlay(
                                Capsule().stroke(store.selected?.id == pack.id ? BenchTheme.accent : BenchTheme.line, lineWidth: 1)
                            )
                            .clipShape(Capsule())
                            .foregroundStyle(BenchTheme.text)
                    }
                }
            }
        }
    }

    private func verdictCard(pack: NamedPack, reading: PackReading) -> some View {
        BenchCard {
            Text("BENCH READING")
                .font(.caption)
                .tracking(1.2)
                .foregroundStyle(BenchTheme.muted)
            Text(reading.verdict.label)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(BenchTheme.verdictColor(reading.verdict))
            Text("Thresholds for the bench, not a warranty test.")
                .font(.footnote)
                .foregroundStyle(BenchTheme.muted)
            ForEach(reading.reasons, id: \.self) { reason in
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(BenchTheme.text)
            }
            if reading.demo {
                Text("Sample pack. These numbers are not from a live battery.")
                    .font(.footnote)
                    .foregroundStyle(BenchTheme.accent)
                    .padding(.top, 4)
            }
        }
    }

    private func identityCard(pack: NamedPack, reading: PackReading) -> some View {
        BenchCard {
            Text("IDENTITY")
                .font(.caption)
                .tracking(1.2)
                .foregroundStyle(BenchTheme.muted)
            Text(pack.name)
                .font(.title3.weight(.semibold))
                .foregroundStyle(BenchTheme.text)
            labeled("Profile", pack.profile.label)
            labeled("Chemistry", pack.chemistry.label)
            labeled("Cells", "\(pack.cellCount)S")
            labeled("Type", pack.typeName)
            labeled("E-serial", pack.eSerial.map(String.init) ?? "—")
            labeled("Note", pack.note ?? reading.note ?? "—")
        }
    }

    private func metricsCard(pack: NamedPack, reading: PackReading) -> some View {
        BenchCard {
            Text("PACK")
                .font(.caption)
                .tracking(1.2)
                .foregroundStyle(BenchTheme.muted)
            HStack(alignment: .firstTextBaseline) {
                Text(reading.packV.map { String(format: "%.2f V", $0) } ?? "—")
                    .font(.system(size: 34, weight: .semibold, design: .monospaced))
                    .foregroundStyle(BenchTheme.text)
                Spacer()
                Text(reading.imbalanceMv.map { "\($0) mV" } ?? "—")
                    .font(.system(.title3, design: .monospaced))
                    .foregroundStyle(BenchTheme.text)
            }
            labeled("Temperature", reading.temperatureC.map { String(format: "%.1f °C", $0) } ?? "—")
            labeled("Cycles", reading.cycles.map { String(format: "%.1f", $0) } ?? "—")
            labeled("Charge state", reading.chargeState.label)
            labeled("Sag", reading.sagMv.map { "\($0) mV" } ?? "—")
            labeled("IR estimate", reading.internalResistanceMohm.map { String(format: "%.1f mΩ", $0) } ?? "—")
            labeled("Health history", "\(pack.readings.count) reading\(pack.readings.count == 1 ? "" : "s")")
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(BenchTheme.muted)
            Spacer()
            Text(value)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(BenchTheme.text)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}
