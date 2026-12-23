import SwiftUI

struct PackEditorView: View {
    @EnvironmentObject private var store: PackStore
    @Environment(\.dismiss) private var dismiss

    var existing: NamedPack?

    @State private var name = ""
    @State private var chemistry: PackChemistry = .liIon
    @State private var profile: PackProfile = .m18
    @State private var cellCount = 5
    @State private var nominalAh = 5.0
    @State private var cellsText = "4100 4100 4100 4100 4100"
    @State private var temperature = "24"
    @State private var cycles = "0"
    @State private var sag = "40"
    @State private var chargeState: ChargeState = .idle
    @State private var note = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Pack") {
                    TextField("Name", text: $name)
                    Picker("Chemistry", selection: $chemistry) {
                        ForEach(PackChemistry.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    Picker("Profile", selection: $profile) {
                        ForEach(PackProfile.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .onChange(of: profile) { newValue in
                        if newValue != .custom { cellCount = newValue.defaultCellCount }
                    }
                    Stepper("Cells: \(cellCount)S", value: $cellCount, in: 1...16)
                    TextField("Nominal Ah", value: $nominalAh, format: .number)
                    TextField("Note", text: $note)
                }
                Section("Latest reading") {
                    TextField("Cell mV, space separated", text: $cellsText)
                    TextField("Temperature °C", text: $temperature)
                    TextField("Cycles", text: $cycles)
                    TextField("Sag mV", text: $sag)
                    Picker("Charge state", selection: $chargeState) {
                        ForEach(ChargeState.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                }
                if let existing {
                    Section("History") {
                        ForEach(existing.readings) { reading in
                            VStack(alignment: .leading) {
                                Text(reading.verdict.label).foregroundStyle(BenchTheme.verdictColor(reading.verdict))
                                Text(reading.atLabel).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("Delete pack", role: .destructive) {
                            store.delete(id: existing.id)
                            dismiss()
                        }
                    }
                }
                if let errorText {
                    Section { Text(errorText).foregroundStyle(.red) }
                }
            }
            .navigationTitle(existing == nil ? "Add pack" : "Edit pack")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .onAppear(perform: hydrate)
        }
    }

    private func hydrate() {
        guard let existing else { return }
        name = existing.name
        chemistry = existing.chemistry
        profile = existing.profile
        cellCount = existing.cellCount
        nominalAh = existing.nominalAh
        note = existing.note ?? ""
        if let reading = existing.latest {
            cellsText = reading.cellsMv.map(String.init).joined(separator: " ")
            temperature = reading.temperatureC.map { String($0) } ?? ""
            cycles = reading.cycles.map { String($0) } ?? ""
            sag = reading.sagMv.map(String.init) ?? ""
            chargeState = reading.chargeState
        }
    }

    private func save() {
        do {
            if var existing {
                existing.name = try PackName.clean(name)
                existing.chemistry = chemistry
                existing.profile = profile
                existing.cellCount = cellCount
                existing.nominalAh = nominalAh
                existing.note = note.isEmpty ? nil : note
                existing.updatedAt = ISO8601DateFormatter().string(from: Date())
                let cells = cellsText.split(separator: " ").compactMap { Int($0) }
                if !cells.isEmpty {
                    let scored = HealthEngine.score(
                        cellsMv: cells,
                        chemistry: chemistry,
                        temperatureC: Double(temperature),
                        cycles: Double(cycles),
                        sagMv: Int(sag)
                    )
                    let stamp = ISO8601DateFormatter().string(from: Date())
                    let reading = PackReading(
                        id: UUID().uuidString,
                        atIso: stamp,
                        atLabel: stamp,
                        cellsMv: cells,
                        packV: scored.packV,
                        imbalanceMv: scored.imbalanceMv,
                        temperatureC: Double(temperature),
                        cycles: Double(cycles),
                        dischargeAh: existing.latest?.dischargeAh,
                        totalCharges: existing.latest?.totalCharges,
                        sagMv: Int(sag),
                        internalResistanceMohm: HealthEngine.estimateResistanceMohm(sagMv: Int(sag), currentA: 10),
                        chargeState: chargeState,
                        verdict: scored.verdict,
                        reasons: scored.reasons,
                        demo: false,
                        note: existing.note,
                        typeCode: existing.typeCode,
                        typeName: existing.typeName,
                        eSerial: existing.eSerial
                    )
                    existing.readings.insert(reading, at: 0)
                }
                store.upsert(existing)
            } else {
                try store.addManual(
                    name: name,
                    chemistry: chemistry,
                    profile: profile,
                    cellCount: cellCount,
                    nominalAh: nominalAh,
                    cellsMv: cellsText.split(separator: " ").compactMap { Int($0) },
                    temperatureC: Double(temperature),
                    cycles: Double(cycles),
                    sagMv: Int(sag),
                    chargeState: chargeState,
                    note: note.isEmpty ? nil : note
                )
            }
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
