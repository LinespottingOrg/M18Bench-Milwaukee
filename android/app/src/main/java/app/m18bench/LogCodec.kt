package app.m18bench

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.time.Instant

object LogCodec {
    private val json = Json { ignoreUnknownKeys = true; prettyPrint = true; encodeDefaults = true }

    fun exportJson(packs: List<NamedPack>): String {
        return json.encodeToString(PackLibraryFile(exportedAt = Instant.now().toString(), batteries = packs))
    }

    fun exportCsv(packs: List<NamedPack>): String {
        val lines = mutableListOf("name,e_serial,type_code,type_name,read_at,verdict,pack_v,imbalance_mv,cell_mv,discharge_ah,cycles,charges,redlink,dumb,thermistor_c,forge_c,pack_note,reasons")
        for (pack in packs) {
            for (reading in pack.readings) {
                val row = listOf(
                    pack.name,
                    pack.eSerial?.toString().orEmpty(),
                    pack.typeCode?.toString().orEmpty(),
                    pack.typeName,
                    reading.atIso,
                    reading.verdict.legacyName(),
                    reading.packV?.toString().orEmpty(),
                    reading.imbalanceMv?.toString().orEmpty(),
                    reading.cellsMv.joinToString(" "),
                    reading.dischargeAh?.toString().orEmpty(),
                    reading.cycles?.toString().orEmpty(),
                    reading.totalCharges?.toString().orEmpty(),
                    "",
                    "",
                    reading.temperatureC?.toString().orEmpty(),
                    "",
                    pack.note ?: reading.note.orEmpty(),
                    reading.reasons.joinToString(" | "),
                )
                lines += row.joinToString(",") { csvCell(it) }
            }
        }
        return lines.joinToString("\n") + "\n"
    }

    fun parse(text: String): List<NamedPack> {
        val trimmed = text.trim()
        if (looksLikeCsv(trimmed)) return parseCsv(trimmed)
        return parseJson(trimmed)
    }

    fun parseJson(text: String): List<NamedPack> {
        val element = json.parseToJsonElement(text)
        runCatching { json.decodeFromString<PackLibraryFile>(text) }.getOrNull()?.batteries
            ?.takeIf { packs -> packs.isNotEmpty() && packs.all { it.readings.isNotEmpty() } }
            ?.let { return it }
        runCatching { json.decodeFromString<List<NamedPack>>(text) }.getOrNull()
            ?.takeIf { packs -> packs.isNotEmpty() && packs.all { it.readings.isNotEmpty() } }
            ?.let { return it }
        val list = extractList(element)
        val packs = list.mapNotNull { coerceLegacy(it) }
        if (packs.isEmpty()) error("No battery logs were in that file.")
        return packs
    }

    fun parseCsv(text: String): List<NamedPack> {
        val rows = text.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }.toList()
        if (rows.isEmpty()) error("That CSV is empty.")
        val columns = splitCsv(rows.first()).map { it.lowercase() }
        if (!columns.contains("name") && !columns.contains("cell_mv")) error("That CSV is not an M18 Bench log.")
        val packs = mutableListOf<NamedPack>()
        for (line in rows.drop(1)) {
            val values = splitCsv(line)
            fun col(name: String): String {
                val idx = columns.indexOf(name)
                return if (idx >= 0 && idx < values.size) values[idx] else ""
            }
            val name = col("name").ifBlank { "Imported pack" }
            val cells = col("cell_mv").split(" ").mapNotNull { it.toIntOrNull() }
            val scored = HealthEngine.score(cells, PackChemistry.liIon, col("thermistor_c").toDoubleOrNull(), col("cycles").toDoubleOrNull(), null)
            val stamp = col("read_at").ifBlank { Instant.now().toString() }
            val reading = PackReading(
                id = "csv-$stamp-$name",
                atIso = stamp,
                atLabel = stamp,
                cellsMv = cells,
                packV = col("pack_v").toDoubleOrNull() ?: scored.packV,
                imbalanceMv = col("imbalance_mv").toIntOrNull() ?: scored.imbalanceMv,
                temperatureC = col("thermistor_c").toDoubleOrNull(),
                cycles = col("cycles").toDoubleOrNull(),
                dischargeAh = col("discharge_ah").toDoubleOrNull(),
                totalCharges = col("charges").toIntOrNull(),
                chargeState = HealthEngine.chargeState(cells, PackChemistry.liIon),
                verdict = verdictFromLegacy(col("verdict")),
                reasons = col("reasons").ifBlank { scored.reasons.joinToString(" | ") }.split(" | "),
                note = col("pack_note").ifBlank { null },
                typeCode = col("type_code").toIntOrNull(),
                typeName = col("type_name").ifBlank { null },
                eSerial = col("e_serial").toIntOrNull(),
            )
            val idx = packs.indexOfFirst { it.name == name && it.eSerial == reading.eSerial }
            if (idx >= 0) {
                val current = packs[idx]
                packs[idx] = current.copy(readings = listOf(reading) + current.readings, updatedAt = stamp)
            } else {
                packs += NamedPack(
                    id = "csv-$name-${reading.eSerial ?: 0}",
                    name = name,
                    chemistry = PackChemistry.liIon,
                    profile = if (cells.size == 5) PackProfile.m18 else PackProfile.custom,
                    cellCount = maxOf(cells.size, 1),
                    eSerial = reading.eSerial,
                    typeCode = reading.typeCode,
                    typeName = reading.typeName ?: "Imported pack",
                    note = reading.note,
                    createdAt = stamp,
                    updatedAt = stamp,
                    readings = listOf(reading),
                )
            }
        }
        if (packs.isEmpty()) error("No battery logs were in that file.")
        return packs
    }

    fun merge(current: List<NamedPack>, incoming: List<NamedPack>): List<NamedPack> {
        val list = current.toMutableList()
        for (item in incoming) {
            val match = list.firstOrNull { it.id == item.id }
                ?: item.eSerial?.let { serial -> list.firstOrNull { it.eSerial == serial } }
            if (match != null) {
                val seen = mutableSetOf<String>()
                val readings = (item.readings + match.readings).filter { seen.add(it.id) }.sortedByDescending { it.atIso }.take(30)
                val merged = match.copy(
                    name = match.name.ifBlank { item.name },
                    readings = readings,
                    updatedAt = readings.firstOrNull()?.atIso ?: match.updatedAt,
                )
                list.removeAll { it.id == match.id }
                list.add(0, merged)
            } else {
                list.add(0, item)
            }
        }
        return list.take(40)
    }

    private fun looksLikeCsv(text: String): Boolean {
        val first = text.lineSequence().firstOrNull().orEmpty().lowercase()
        return first.contains("cell_mv") || first.startsWith("name,")
    }

    private fun csvCell(value: String): String {
        return if (value.contains(",") || value.contains("\"") || value.contains("\n")) {
            "\"${value.replace("\"", "\"\"")}\""
        } else value
    }

    private fun splitCsv(line: String): List<String> {
        val result = mutableListOf<String>()
        val current = StringBuilder()
        var quoted = false
        var i = 0
        while (i < line.length) {
            val ch = line[i]
            if (quoted) {
                if (ch == '"') {
                    if (i + 1 < line.length && line[i + 1] == '"') {
                        current.append('"'); i++
                    } else quoted = false
                } else current.append(ch)
            } else if (ch == '"') quoted = true
            else if (ch == ',') {
                result += current.toString(); current.clear()
            } else current.append(ch)
            i++
        }
        result += current.toString()
        return result
    }

    private fun extractList(element: JsonElement): List<JsonElement> = when (element) {
        is JsonArray -> element
        is JsonObject -> element["batteries"]?.jsonArray ?: if (element["report"] != null) listOf(element) else emptyList()
        else -> emptyList()
    }

    private fun coerceLegacy(element: JsonElement): NamedPack? {
        val obj = element as? JsonObject ?: return null
        runCatching { json.decodeFromJsonElement(NamedPack.serializer(), obj) }.getOrNull()
            ?.takeIf { it.readings.isNotEmpty() }
            ?.let { return it }
        val reads = obj["reads"] as? JsonArray ?: JsonArray(emptyList())
        val readings = mutableListOf<PackReading>()
        if (reads.isEmpty()) {
            obj["report"]?.let { readingFromLegacy(it.jsonObject, "import") }?.let { readings += it }
        }
        for (readEl in reads) {
            val read = readEl.jsonObject
            val report = (read["report"] as? JsonObject) ?: read
            readingFromLegacy(report, read["id"]?.jsonPrimitive?.contentOrNull ?: "r", read["atIso"]?.jsonPrimitive?.contentOrNull, read["at"]?.jsonPrimitive?.contentOrNull)?.let { readings += it }
        }
        val first = readings.firstOrNull() ?: return null
        val name = obj["name"]?.jsonPrimitive?.contentOrNull?.trim().orEmpty().ifBlank { first.typeName ?: "Imported pack" }
        return NamedPack(
            id = obj["id"]?.jsonPrimitive?.contentOrNull ?: "b-${first.id}",
            name = name,
            chemistry = PackChemistry.liIon,
            profile = PackProfile.m18,
            cellCount = maxOf(first.cellsMv.size, 5),
            eSerial = obj.int("eSerial") ?: first.eSerial,
            typeCode = obj.int("typeCode") ?: first.typeCode,
            typeName = obj["typeName"]?.jsonPrimitive?.contentOrNull ?: first.typeName ?: "Imported pack",
            note = first.note,
            createdAt = obj["createdAt"]?.jsonPrimitive?.contentOrNull ?: first.atIso,
            updatedAt = obj["updatedAt"]?.jsonPrimitive?.contentOrNull ?: first.atIso,
            readings = readings,
        )
    }

    private fun readingFromLegacy(report: JsonObject, fallbackId: String, atIso: String? = null, atLabel: String? = null): PackReading? {
        val cells = report["cellsMv"]?.jsonArray?.mapNotNull { it.jsonPrimitive.intOrNull } ?: emptyList()
        val stamp = atIso ?: report["readAtIso"]?.jsonPrimitive?.contentOrNull ?: Instant.now().toString()
        val scored = HealthEngine.score(cells, PackChemistry.liIon, report.double("forgeC") ?: report.double("thermistorC"), report.double("cycles"), null)
        return PackReading(
            id = fallbackId,
            atIso = stamp,
            atLabel = atLabel ?: report["readAtLabel"]?.jsonPrimitive?.contentOrNull ?: stamp,
            cellsMv = cells,
            packV = report.double("packV") ?: scored.packV,
            imbalanceMv = report.int("imbalanceMv") ?: scored.imbalanceMv,
            temperatureC = report.double("forgeC") ?: report.double("thermistorC"),
            cycles = report.double("cycles"),
            dischargeAh = report.double("dischargeAh"),
            totalCharges = report.int("totalCharges"),
            chargeState = HealthEngine.chargeState(cells, PackChemistry.liIon),
            verdict = verdictFromLegacy(report["verdict"]?.jsonPrimitive?.contentOrNull),
            reasons = report["reasons"]?.jsonArray?.mapNotNull { it.jsonPrimitive.contentOrNull } ?: scored.reasons,
            demo = report["demo"]?.jsonPrimitive?.booleanOrNull ?: false,
            note = report["note"]?.jsonPrimitive?.contentOrNull,
            typeCode = report.int("typeCode"),
            typeName = report["typeName"]?.jsonPrimitive?.contentOrNull,
            eSerial = report.int("eSerial"),
        )
    }

    private fun JsonObject.int(key: String) = this[key]?.jsonPrimitive?.intOrNull
    private fun JsonObject.double(key: String) = this[key]?.jsonPrimitive?.doubleOrNull
}
