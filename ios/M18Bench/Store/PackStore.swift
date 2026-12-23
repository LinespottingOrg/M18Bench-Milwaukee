import Foundation
import Combine

@MainActor
final class PackStore: ObservableObject {
    @Published var packs: [NamedPack] = []
    @Published var selectedId: String?
    @Published var banner: String?

    private let fileURL: URL
    private let seededKey = "m18bench.seeded.v1"

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.fileURL = dir.appendingPathComponent("m18bench-packs.json")
        }
        load()
    }

    var selected: NamedPack? {
        packs.first(where: { $0.id == selectedId }) ?? packs.first
    }

    func load() {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([NamedPack].self, from: data),
           !decoded.isEmpty {
            packs = decoded
            selectedId = decoded.first?.id
            return
        }
        seedSamples()
    }

    func seedSamples() {
        packs = SamplePacks.all()
        selectedId = packs.first?.id
        persist()
        UserDefaults.standard.set(true, forKey: seededKey)
    }

    func persist() {
        do {
            let data = try JSONEncoder().encode(packs)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            banner = "Could not save packs on this device."
        }
    }

    func select(_ id: String) {
        selectedId = id
    }

    func upsert(_ pack: NamedPack) {
        if let idx = packs.firstIndex(where: { $0.id == pack.id }) {
            packs[idx] = pack
        } else {
            packs.insert(pack, at: 0)
        }
        selectedId = pack.id
        persist()
    }

    func rename(id: String, name: String) throws {
        let clean = try PackName.clean(name)
        guard let idx = packs.firstIndex(where: { $0.id == id }) else { return }
        packs[idx].name = clean
        packs[idx].updatedAt = ISO8601DateFormatter().string(from: Date())
        persist()
    }

    func delete(id: String) {
        packs.removeAll { $0.id == id }
        if selectedId == id { selectedId = packs.first?.id }
        persist()
    }

    func addManual(
        name: String,
        chemistry: PackChemistry,
        profile: PackProfile,
        cellCount: Int,
        nominalAh: Double,
        cellsMv: [Int],
        temperatureC: Double?,
        cycles: Double?,
        sagMv: Int?,
        chargeState: ChargeState,
        note: String?
    ) throws {
        let clean = try PackName.clean(name)
        let count = max(1, min(cellCount, 16))
        var cells = cellsMv
        if cells.count != count {
            cells = Array(repeating: chemistry.cellFullMv - 80, count: count)
        }
        let scored = HealthEngine.score(
            cellsMv: cells,
            chemistry: chemistry,
            temperatureC: temperatureC,
            cycles: cycles,
            sagMv: sagMv
        )
        let stamp = ISO8601DateFormatter().string(from: Date())
        let reading = PackReading(
            id: UUID().uuidString,
            atIso: stamp,
            atLabel: stamp,
            cellsMv: cells,
            packV: scored.packV,
            imbalanceMv: scored.imbalanceMv,
            temperatureC: temperatureC,
            cycles: cycles,
            dischargeAh: nil,
            totalCharges: nil,
            sagMv: sagMv,
            internalResistanceMohm: HealthEngine.estimateResistanceMohm(sagMv: sagMv, currentA: 10),
            chargeState: chargeState,
            verdict: scored.verdict,
            reasons: scored.reasons,
            demo: false,
            note: note,
            typeCode: nil,
            typeName: "\(chemistry.label) \(count)S",
            eSerial: nil
        )
        let pack = NamedPack(
            id: UUID().uuidString,
            name: clean,
            chemistry: chemistry,
            profile: profile,
            cellCount: count,
            nominalAh: nominalAh,
            eSerial: nil,
            typeCode: nil,
            typeName: reading.typeName ?? clean,
            note: note,
            createdAt: stamp,
            updatedAt: stamp,
            readings: [reading],
            benchLogs: []
        )
        upsert(pack)
    }

    func importData(_ data: Data) throws {
        let incoming = try LogCodec.parse(data)
        packs = LogCodec.merge(current: packs, incoming: incoming)
        selectedId = packs.first?.id
        persist()
        banner = "Imported \(incoming.count) pack\(incoming.count == 1 ? "" : "s")."
    }

    func exportJSON() throws -> Data { try LogCodec.exportJSON(packs) }
    func exportCSV() -> String { LogCodec.exportCSV(packs) }
}
