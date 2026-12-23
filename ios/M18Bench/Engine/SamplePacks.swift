import Foundation

enum SamplePacks {
    static func all(now: Date = Date()) -> [NamedPack] {
        [
            m18(
                id: "sample-healthy",
                name: "Healthy 5Ah XC",
                typeCode: 424,
                typeName: "5Ah XC (5s2p 18650) (>= Sep 2023)",
                serial: 1842291,
                ah: 5,
                cells: [4118, 4124, 4110, 4122, 4108],
                temp: 22,
                cycles: 84,
                dischargeAh: 420,
                charges: 160,
                sag: 40,
                note: "SITE VAN 2",
                now: now
            ),
            m18(
                id: "sample-tired",
                name: "Tired 8Ah HO",
                typeCode: 107,
                typeName: "8Ah HO (5s2p 21700)",
                serial: 662104,
                ah: 8,
                cells: [4010, 3980, 3940, 3990, 3960],
                temp: 28.5,
                cycles: 800,
                dischargeAh: 6400,
                charges: 260,
                sag: 140,
                note: "HIRE FLEET",
                now: now,
                overheat: 6,
                lowVoltageEvents: 11,
                lowVoltageCharges: 7
            ),
            m18(
                id: "sample-sag",
                name: "Sagging 12Ah Forge",
                typeCode: 384,
                typeName: "12Ah Forge (5s3p 21700 tabless)",
                serial: 2201884,
                ah: 12,
                cells: [4100, 4090, 3880, 4088, 4070],
                temp: 36.5,
                cycles: 75,
                dischargeAh: 900,
                charges: 56,
                sag: 280,
                note: "FORGE DEMO",
                now: now,
                overheat: 1,
                lowVoltageEvents: 1
            ),
            generic(
                id: "sample-4s-liion",
                name: "Shop 4S Li-Ion",
                chemistry: .liIon,
                profile: .generic4s,
                cells: [3988, 3994, 3979, 3985],
                temp: 24,
                cycles: 42,
                ah: 5,
                sag: 55,
                now: now
            ),
            generic(
                id: "sample-lifepo4",
                name: "House 4S LiFePO4",
                chemistry: .liFePO4,
                profile: .generic4s,
                cells: [3320, 3314, 3328, 3318],
                temp: 21,
                cycles: 120,
                ah: 20,
                sag: 30,
                now: now
            ),
            generic(
                id: "sample-nimh",
                name: "Radio 8S NiMH",
                chemistry: .niMH,
                profile: .custom,
                cells: [1288, 1294, 1279, 1285, 1290, 1282, 1287, 1291],
                temp: 23,
                cycles: 60,
                ah: 2.5,
                sag: 35,
                now: now
            ),
        ]
    }

    static func benchLog(for pack: NamedPack, now: Date = Date()) -> BenchLog {
        let start = ISO8601DateFormatter().string(from: now.addingTimeInterval(-1800))
        let base = pack.latest?.packV ?? Double(pack.cellCount) * 3.7
        var samples: [BenchSample] = []
        for i in 0..<12 {
            let t = Double(i) * 30
            let drop = Double(i) * 0.04
            samples.append(
                BenchSample(
                    id: "\(pack.id)-s\(i)",
                    tSec: t,
                    packV: ((base - drop) * 100).rounded() / 100,
                    currentA: pack.profile == .m18 ? 18 + Double(i % 3) : 6,
                    temperatureC: (pack.latest?.temperatureC ?? 24) + Double(i) * 0.15,
                    cellsMv: pack.latest?.cellsMv
                )
            )
        }
        return BenchLog(
            id: "\(pack.id)-discharge",
            kind: "discharge",
            startedAtIso: start,
            title: "Sample discharge bench",
            samples: samples
        )
    }

    private static func m18(
        id: String,
        name: String,
        typeCode: Int,
        typeName: String,
        serial: Int,
        ah: Double,
        cells: [Int],
        temp: Double,
        cycles: Double,
        dischargeAh: Double,
        charges: Int,
        sag: Int,
        note: String,
        now: Date,
        overheat: Int? = 0,
        lowVoltageEvents: Int? = 0,
        lowVoltageCharges: Int? = 0
    ) -> NamedPack {
        let scored = HealthEngine.score(
            cellsMv: cells,
            chemistry: .liIon,
            temperatureC: temp,
            cycles: cycles,
            sagMv: sag,
            overheat: overheat,
            lowVoltageEvents: lowVoltageEvents,
            lowVoltageCharges: lowVoltageCharges
        )
        let stamp = ISO8601DateFormatter().string(from: now)
        let reading = PackReading(
            id: "\(id)-r1",
            atIso: stamp,
            atLabel: "Sample data",
            cellsMv: cells,
            packV: scored.packV,
            imbalanceMv: scored.imbalanceMv,
            temperatureC: temp,
            cycles: cycles,
            dischargeAh: dischargeAh,
            totalCharges: charges,
            sagMv: sag,
            internalResistanceMohm: HealthEngine.estimateResistanceMohm(sagMv: sag, currentA: 18),
            chargeState: HealthEngine.chargeState(cellsMv: cells, chemistry: .liIon),
            verdict: scored.verdict,
            reasons: scored.reasons,
            demo: true,
            note: note,
            typeCode: typeCode,
            typeName: typeName,
            eSerial: serial
        )
        var pack = NamedPack(
            id: id,
            name: name,
            chemistry: .liIon,
            profile: .m18,
            cellCount: 5,
            nominalAh: ah,
            eSerial: serial,
            typeCode: typeCode,
            typeName: typeName,
            note: note,
            createdAt: stamp,
            updatedAt: stamp,
            readings: [reading],
            benchLogs: []
        )
        pack.benchLogs = [benchLog(for: pack, now: now)]
        return pack
    }

    private static func generic(
        id: String,
        name: String,
        chemistry: PackChemistry,
        profile: PackProfile,
        cells: [Int],
        temp: Double,
        cycles: Double,
        ah: Double,
        sag: Int,
        now: Date
    ) -> NamedPack {
        let scored = HealthEngine.score(
            cellsMv: cells,
            chemistry: chemistry,
            temperatureC: temp,
            cycles: cycles,
            sagMv: sag
        )
        let stamp = ISO8601DateFormatter().string(from: now)
        let reading = PackReading(
            id: "\(id)-r1",
            atIso: stamp,
            atLabel: "Sample data",
            cellsMv: cells,
            packV: scored.packV,
            imbalanceMv: scored.imbalanceMv,
            temperatureC: temp,
            cycles: cycles,
            dischargeAh: cycles * ah,
            totalCharges: Int(cycles),
            sagMv: sag,
            internalResistanceMohm: HealthEngine.estimateResistanceMohm(sagMv: sag, currentA: 6),
            chargeState: HealthEngine.chargeState(cellsMv: cells, chemistry: chemistry),
            verdict: scored.verdict,
            reasons: scored.reasons,
            demo: true,
            note: nil,
            typeCode: nil,
            typeName: "\(chemistry.label) \(cells.count)S",
            eSerial: nil
        )
        var pack = NamedPack(
            id: id,
            name: name,
            chemistry: chemistry,
            profile: profile,
            cellCount: cells.count,
            nominalAh: ah,
            eSerial: nil,
            typeCode: nil,
            typeName: "\(chemistry.label) \(cells.count)S",
            note: nil,
            createdAt: stamp,
            updatedAt: stamp,
            readings: [reading],
            benchLogs: []
        )
        pack.benchLogs = [benchLog(for: pack, now: now)]
        return pack
    }
}
