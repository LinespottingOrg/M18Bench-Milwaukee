import Foundation

enum LogCodec {
    static func exportJSON(_ packs: [NamedPack]) throws -> Data {
        let file = PackLibraryFile(
            app: "M18 Bench",
            exportedAt: ISO8601DateFormatter().string(from: Date()),
            batteries: packs
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    static func exportCSV(_ packs: [NamedPack]) -> String {
        var lines = [
            "name,e_serial,type_code,type_name,read_at,verdict,pack_v,imbalance_mv,cell_mv,discharge_ah,cycles,charges,redlink,dumb,thermistor_c,forge_c,pack_note,reasons"
        ]
        for pack in packs {
            for reading in pack.readings {
                let cells = reading.cellsMv.map(String.init).joined(separator: " ")
                let row: [String] = [
                    pack.name,
                    pack.eSerial.map(String.init) ?? "",
                    pack.typeCode.map(String.init) ?? "",
                    pack.typeName,
                    reading.atIso,
                    reading.verdict.legacyName,
                    reading.packV.map { String($0) } ?? "",
                    reading.imbalanceMv.map(String.init) ?? "",
                    cells,
                    reading.dischargeAh.map { String($0) } ?? "",
                    reading.cycles.map { String($0) } ?? "",
                    reading.totalCharges.map(String.init) ?? "",
                    "",
                    "",
                    reading.temperatureC.map { String($0) } ?? "",
                    "",
                    pack.note ?? reading.note ?? "",
                    reading.reasons.joined(separator: " | "),
                ]
                lines.append(row.map(csvCell).joined(separator: ","))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func parse(_ data: Data) throws -> [NamedPack] {
        if let text = String(data: data, encoding: .utf8), looksLikeCSV(text) {
            return try parseCSV(text)
        }
        return try parseJSON(data)
    }

    static func parseJSON(_ data: Data) throws -> [NamedPack] {
        let decoder = JSONDecoder()
        if let file = try? decoder.decode(PackLibraryFile.self, from: data), !file.batteries.isEmpty {
            return file.batteries
        }
        if let packs = try? decoder.decode([NamedPack].self, from: data), !packs.isEmpty {
            return packs
        }
        guard let raw = try JSONSerialization.jsonObject(with: data) as? Any else {
            throw PackError.badImport("That file is not JSON.")
        }
        let list = extractList(raw)
        let packs = list.compactMap(coerceLegacy)
        if packs.isEmpty { throw PackError.badImport("No battery logs were in that file.") }
        return packs
    }

    static func parseCSV(_ text: String) throws -> [NamedPack] {
        let rows = text.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard let header = rows.first else { throw PackError.badImport("That CSV is empty.") }
        let columns = splitCSV(header).map { $0.lowercased() }
        guard columns.contains("name") || columns.contains("cell_mv") else {
            throw PackError.badImport("That CSV is not an M18 Bench log.")
        }
        var packs: [NamedPack] = []
        for line in rows.dropFirst() {
            let values = splitCSV(line)
            func col(_ name: String) -> String {
                guard let idx = columns.firstIndex(of: name), idx < values.count else { return "" }
                return values[idx]
            }
            let name = col("name").isEmpty ? "Imported pack" : col("name")
            let cells = col("cell_mv").split(separator: " ").compactMap { Int($0) }
            let chemistry: PackChemistry = .liIon
            let scored = HealthEngine.score(
                cellsMv: cells,
                chemistry: chemistry,
                temperatureC: Double(col("thermistor_c")),
                cycles: Double(col("cycles")),
                sagMv: nil
            )
            let stamp = col("read_at").isEmpty ? ISO8601DateFormatter().string(from: Date()) : col("read_at")
            let reading = PackReading(
                id: "csv-\(stamp)-\(name)",
                atIso: stamp,
                atLabel: stamp,
                cellsMv: cells,
                packV: Double(col("pack_v")) ?? scored.packV,
                imbalanceMv: Int(col("imbalance_mv")) ?? scored.imbalanceMv,
                temperatureC: Double(col("thermistor_c")),
                cycles: Double(col("cycles")),
                dischargeAh: Double(col("discharge_ah")),
                totalCharges: Int(col("charges")),
                sagMv: nil,
                internalResistanceMohm: nil,
                chargeState: HealthEngine.chargeState(cellsMv: cells, chemistry: chemistry),
                verdict: BenchVerdict.fromLegacy(col("verdict")),
                reasons: col("reasons").isEmpty ? scored.reasons : col("reasons").components(separatedBy: " | "),
                demo: false,
                note: col("pack_note"),
                typeCode: Int(col("type_code")),
                typeName: col("type_name"),
                eSerial: Int(col("e_serial"))
            )
            if let idx = packs.firstIndex(where: { $0.name == name && $0.eSerial == reading.eSerial }) {
                packs[idx].readings.insert(reading, at: 0)
                packs[idx].updatedAt = stamp
            } else {
                packs.append(
                    NamedPack(
                        id: "csv-\(name)-\(reading.eSerial ?? 0)",
                        name: name,
                        chemistry: chemistry,
                        profile: cells.count == 5 ? .m18 : .custom,
                        cellCount: max(cells.count, 1),
                        nominalAh: 0,
                        eSerial: reading.eSerial,
                        typeCode: reading.typeCode,
                        typeName: reading.typeName ?? "Imported pack",
                        note: reading.note,
                        createdAt: stamp,
                        updatedAt: stamp,
                        readings: [reading],
                        benchLogs: []
                    )
                )
            }
        }
        if packs.isEmpty { throw PackError.badImport("No battery logs were in that file.") }
        return packs
    }

    static func merge(current: [NamedPack], incoming: [NamedPack]) -> [NamedPack] {
        var list = current
        for item in incoming {
            let match = list.first(where: { $0.id == item.id })
                ?? (item.eSerial != nil ? list.first(where: { $0.eSerial == item.eSerial }) : nil)
            if let match, let idx = list.firstIndex(where: { $0.id == match.id }) {
                var merged = match
                var seen = Set<String>()
                var readings: [PackReading] = []
                for reading in item.readings + match.readings {
                    if seen.contains(reading.id) { continue }
                    seen.insert(reading.id)
                    readings.append(reading)
                }
                readings.sort { $0.atIso > $1.atIso }
                merged.readings = Array(readings.prefix(30))
                merged.updatedAt = merged.readings.first?.atIso ?? match.updatedAt
                if merged.name.isEmpty { merged.name = item.name }
                list.remove(at: idx)
                list.insert(merged, at: 0)
            } else {
                list.insert(item, at: 0)
            }
        }
        return Array(list.prefix(40))
    }

    private static func looksLikeCSV(_ text: String) -> Bool {
        let first = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return first.lowercased().contains("cell_mv") || first.lowercased().hasPrefix("name,")
    }

    private static func csvCell(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }

    private static func splitCSV(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var quoted = false
        var i = line.startIndex
        while i < line.endIndex {
            let ch = line[i]
            if quoted {
                if ch == "\"" {
                    let next = line.index(after: i)
                    if next < line.endIndex && line[next] == "\"" {
                        current.append("\"")
                        i = next
                    } else {
                        quoted = false
                    }
                } else {
                    current.append(ch)
                }
            } else if ch == "\"" {
                quoted = true
            } else if ch == "," {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
            i = line.index(after: i)
        }
        result.append(current)
        return result
    }

    private static func extractList(_ raw: Any) -> [Any] {
        if let array = raw as? [Any] { return array }
        guard let obj = raw as? [String: Any] else { return [] }
        if let batteries = obj["batteries"] as? [Any] { return batteries }
        if obj["report"] != nil { return [obj] }
        return []
    }

    private static func coerceLegacy(_ raw: Any) -> NamedPack? {
        guard let obj = raw as? [String: Any] else { return nil }
        if let data = try? JSONSerialization.data(withJSONObject: obj),
           let pack = try? JSONDecoder().decode(NamedPack.self, from: data) {
            return pack
        }
        let reads = obj["reads"] as? [[String: Any]] ?? []
        var readings: [PackReading] = []
        if reads.isEmpty, let report = obj["report"] as? [String: Any] {
            if let reading = readingFromLegacy(report, fallbackId: "import") { readings.append(reading) }
        }
        for read in reads {
            let report = read["report"] as? [String: Any] ?? read
            let id = (read["id"] as? String) ?? UUID().uuidString
            if let reading = readingFromLegacy(report, fallbackId: id, atIso: read["atIso"] as? String, atLabel: read["at"] as? String) {
                readings.append(reading)
            }
        }
        guard let first = readings.first else { return nil }
        let name = (obj["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let stamp = first.atIso
        return NamedPack(
            id: (obj["id"] as? String) ?? "b-\(first.id)",
            name: (name?.isEmpty == false ? name! : (first.typeName ?? "Imported pack")),
            chemistry: .liIon,
            profile: .m18,
            cellCount: max(first.cellsMv.count, 5),
            nominalAh: 0,
            eSerial: intValue(obj["eSerial"]) ?? first.eSerial,
            typeCode: intValue(obj["typeCode"]) ?? first.typeCode,
            typeName: (obj["typeName"] as? String) ?? first.typeName ?? "Imported pack",
            note: first.note,
            createdAt: (obj["createdAt"] as? String) ?? stamp,
            updatedAt: (obj["updatedAt"] as? String) ?? stamp,
            readings: readings,
            benchLogs: []
        )
    }

    private static func readingFromLegacy(
        _ report: [String: Any],
        fallbackId: String,
        atIso: String? = nil,
        atLabel: String? = nil
    ) -> PackReading? {
        let cells = (report["cellsMv"] as? [Int]) ?? (report["cellsMv"] as? [NSNumber])?.map(\.intValue) ?? []
        let stamp = atIso ?? (report["readAtIso"] as? String) ?? ISO8601DateFormatter().string(from: Date())
        let chemistry = PackChemistry.liIon
        let scored = HealthEngine.score(
            cellsMv: cells,
            chemistry: chemistry,
            temperatureC: doubleValue(report["forgeC"]) ?? doubleValue(report["thermistorC"]),
            cycles: doubleValue(report["cycles"]),
            sagMv: nil
        )
        return PackReading(
            id: fallbackId,
            atIso: stamp,
            atLabel: atLabel ?? (report["readAtLabel"] as? String) ?? stamp,
            cellsMv: cells,
            packV: doubleValue(report["packV"]) ?? scored.packV,
            imbalanceMv: intValue(report["imbalanceMv"]) ?? scored.imbalanceMv,
            temperatureC: doubleValue(report["forgeC"]) ?? doubleValue(report["thermistorC"]),
            cycles: doubleValue(report["cycles"]),
            dischargeAh: doubleValue(report["dischargeAh"]),
            totalCharges: intValue(report["totalCharges"]),
            sagMv: nil,
            internalResistanceMohm: nil,
            chargeState: HealthEngine.chargeState(cellsMv: cells, chemistry: chemistry),
            verdict: BenchVerdict.fromLegacy(report["verdict"] as? String),
            reasons: (report["reasons"] as? [String]) ?? scored.reasons,
            demo: (report["demo"] as? Bool) ?? false,
            note: report["note"] as? String,
            typeCode: intValue(report["typeCode"]),
            typeName: report["typeName"] as? String,
            eSerial: intValue(report["eSerial"])
        )
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let n = raw as? Int { return n }
        if let n = raw as? NSNumber { return n.intValue }
        if let s = raw as? String { return Int(s) }
        return nil
    }

    private static func doubleValue(_ raw: Any?) -> Double? {
        if let n = raw as? Double { return n }
        if let n = raw as? NSNumber { return n.doubleValue }
        if let s = raw as? String { return Double(s) }
        return nil
    }
}
