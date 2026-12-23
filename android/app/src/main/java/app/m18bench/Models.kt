package app.m18bench

import kotlinx.serialization.Serializable

@Serializable
enum class PackChemistry { liIon, liFePO4, niMH }

@Serializable
enum class PackProfile { m18, generic3s, generic4s, generic5s, generic6s, generic10s, custom }

@Serializable
enum class ChargeState { unknown, charging, discharging, idle, full, empty }

@Serializable
enum class BenchVerdict { pass, warn, fail }

fun PackChemistry.label() = when (this) {
    PackChemistry.liIon -> "Li-Ion"
    PackChemistry.liFePO4 -> "LiFePO4"
    PackChemistry.niMH -> "NiMH"
}

fun PackChemistry.cellFullMv() = when (this) {
    PackChemistry.liIon -> 4200
    PackChemistry.liFePO4 -> 3650
    PackChemistry.niMH -> 1450
}

fun PackChemistry.cellEmptyMv() = when (this) {
    PackChemistry.liIon -> 3000
    PackChemistry.liFePO4 -> 2800
    PackChemistry.niMH -> 1000
}

fun PackChemistry.cellFloorMv() = when (this) {
    PackChemistry.liIon -> 2500
    PackChemistry.liFePO4 -> 2500
    PackChemistry.niMH -> 900
}

fun PackProfile.label() = when (this) {
    PackProfile.m18 -> "M18 18V / 5S"
    PackProfile.generic3s -> "Generic 3S"
    PackProfile.generic4s -> "Generic 4S"
    PackProfile.generic5s -> "Generic 5S"
    PackProfile.generic6s -> "Generic 6S"
    PackProfile.generic10s -> "Generic 10S"
    PackProfile.custom -> "Custom cell count"
}

fun PackProfile.defaultCellCount() = when (this) {
    PackProfile.m18, PackProfile.generic5s -> 5
    PackProfile.generic3s -> 3
    PackProfile.generic4s -> 4
    PackProfile.generic6s -> 6
    PackProfile.generic10s -> 10
    PackProfile.custom -> 4
}

fun ChargeState.label() = name.replaceFirstChar { it.uppercase() }

fun BenchVerdict.label() = when (this) {
    BenchVerdict.pass -> "Pass"
    BenchVerdict.warn -> "Watch"
    BenchVerdict.fail -> "Fail"
}

fun BenchVerdict.legacyName() = when (this) {
    BenchVerdict.pass -> "serviceable"
    BenchVerdict.warn -> "watch"
    BenchVerdict.fail -> "retire"
}

fun verdictFromLegacy(value: String?): BenchVerdict = when (value?.lowercase()) {
    "serviceable", "pass" -> BenchVerdict.pass
    "retire", "fail" -> BenchVerdict.fail
    else -> BenchVerdict.warn
}

@Serializable
data class PackReading(
    val id: String,
    val atIso: String,
    val atLabel: String,
    val cellsMv: List<Int> = emptyList(),
    val packV: Double? = null,
    val imbalanceMv: Int? = null,
    val temperatureC: Double? = null,
    val cycles: Double? = null,
    val dischargeAh: Double? = null,
    val totalCharges: Int? = null,
    val sagMv: Int? = null,
    val internalResistanceMohm: Double? = null,
    val chargeState: ChargeState = ChargeState.unknown,
    val verdict: BenchVerdict = BenchVerdict.warn,
    val reasons: List<String> = emptyList(),
    val demo: Boolean = false,
    val note: String? = null,
    val typeCode: Int? = null,
    val typeName: String? = null,
    val eSerial: Int? = null,
)

@Serializable
data class BenchSample(
    val id: String,
    val tSec: Double,
    val packV: Double,
    val currentA: Double,
    val temperatureC: Double? = null,
    val cellsMv: List<Int>? = null,
)

@Serializable
data class BenchLog(
    val id: String,
    val kind: String,
    val startedAtIso: String,
    val title: String,
    val samples: List<BenchSample> = emptyList(),
)

@Serializable
data class NamedPack(
    val id: String,
    val name: String,
    val chemistry: PackChemistry = PackChemistry.liIon,
    val profile: PackProfile = PackProfile.m18,
    val cellCount: Int = 5,
    val nominalAh: Double = 0.0,
    val eSerial: Int? = null,
    val typeCode: Int? = null,
    val typeName: String = "Pack",
    val note: String? = null,
    val createdAt: String,
    val updatedAt: String,
    val readings: List<PackReading> = emptyList(),
    val benchLogs: List<BenchLog> = emptyList(),
) {
    val latest: PackReading? get() = readings.firstOrNull()
}

@Serializable
data class PackLibraryFile(
    val app: String = "M18 Bench",
    val exportedAt: String,
    val batteries: List<NamedPack> = emptyList(),
)

fun cleanPackName(input: String): String {
    val name = input.replace(Regex("[\\u0000-\\u001f]"), "").trim().take(40)
    if (name.isEmpty()) error("Give the battery a name.")
    return name
}
