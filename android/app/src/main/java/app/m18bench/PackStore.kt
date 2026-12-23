package app.m18bench

import android.content.Context
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File
import java.time.Instant
import java.util.UUID

class PackStore(context: Context) {
    private val file = File(context.filesDir, "m18bench-packs.json")
    private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }
    var packs: List<NamedPack> = emptyList()
        private set
    var selectedId: String? = null
        private set

    val selected: NamedPack? get() = packs.firstOrNull { it.id == selectedId } ?: packs.firstOrNull()

    init {
        load()
    }

    fun load() {
        if (file.exists()) {
            val decoded = runCatching { json.decodeFromString<List<NamedPack>>(file.readText()) }.getOrNull()
            if (!decoded.isNullOrEmpty()) {
                packs = decoded
                selectedId = decoded.first().id
                return
            }
        }
        seedSamples()
    }

    fun seedSamples() {
        packs = SamplePacks.all()
        selectedId = packs.firstOrNull()?.id
        persist()
    }

    fun persist() {
        file.writeText(json.encodeToString(packs))
    }

    fun select(id: String) {
        selectedId = id
    }

    fun upsert(pack: NamedPack) {
        packs = listOf(pack) + packs.filter { it.id != pack.id }
        selectedId = pack.id
        persist()
    }

    fun delete(id: String) {
        packs = packs.filter { it.id != id }
        if (selectedId == id) selectedId = packs.firstOrNull()?.id
        persist()
    }

    fun addManual(
        name: String,
        chemistry: PackChemistry,
        profile: PackProfile,
        cellCount: Int,
        nominalAh: Double,
        cellsMv: List<Int>,
        temperatureC: Double?,
        cycles: Double?,
        sagMv: Int?,
        chargeState: ChargeState,
        note: String?,
    ) {
        val clean = cleanPackName(name)
        val count = cellCount.coerceIn(1, 16)
        val cells = if (cellsMv.size == count) cellsMv else List(count) { chemistry.cellFullMv() - 80 }
        val scored = HealthEngine.score(cells, chemistry, temperatureC, cycles, sagMv)
        val stamp = Instant.now().toString()
        val reading = PackReading(
            id = UUID.randomUUID().toString(),
            atIso = stamp,
            atLabel = stamp,
            cellsMv = cells,
            packV = scored.packV,
            imbalanceMv = scored.imbalanceMv,
            temperatureC = temperatureC,
            cycles = cycles,
            sagMv = sagMv,
            internalResistanceMohm = HealthEngine.estimateResistanceMohm(sagMv, 10.0),
            chargeState = chargeState,
            verdict = scored.verdict,
            reasons = scored.reasons,
            note = note,
            typeName = "${chemistry.label()} ${count}S",
        )
        upsert(
            NamedPack(
                id = UUID.randomUUID().toString(),
                name = clean,
                chemistry = chemistry,
                profile = profile,
                cellCount = count,
                nominalAh = nominalAh,
                typeName = reading.typeName ?: clean,
                note = note,
                createdAt = stamp,
                updatedAt = stamp,
                readings = listOf(reading),
            )
        )
    }

    fun importText(text: String): Int {
        val incoming = LogCodec.parse(text)
        packs = LogCodec.merge(packs, incoming)
        selectedId = packs.firstOrNull()?.id
        persist()
        return incoming.size
    }
}
