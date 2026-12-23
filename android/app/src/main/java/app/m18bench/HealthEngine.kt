package app.m18bench

import kotlin.math.roundToInt

data class ScoreResult(
    val verdict: BenchVerdict,
    val reasons: List<String>,
    val imbalanceMv: Int?,
    val packV: Double?,
)

object HealthEngine {
    fun score(
        cellsMv: List<Int>,
        chemistry: PackChemistry,
        temperatureC: Double?,
        cycles: Double?,
        sagMv: Int?,
        overheat: Int? = null,
        lowVoltageEvents: Int? = null,
        lowVoltageCharges: Int? = null,
    ): ScoreResult {
        if (cellsMv.isEmpty()) {
            return ScoreResult(BenchVerdict.warn, listOf("Cell voltages did not come back, so this is not a verdict."), null, null)
        }
        val minMv = cellsMv.min()
        val maxMv = cellsMv.max()
        val imbalance = maxMv - minMv
        val packV = ((cellsMv.sum() / 1000.0) * 100).roundToInt() / 100.0
        val weak = cellsMv.indexOf(minMv) + 1
        var level = 0
        val reasons = mutableListOf<String>()
        if (cellsMv.any { it < chemistry.cellFloorMv() }) {
            level = 2
            reasons += "Cell $weak is under ${chemistry.cellFloorMv()} mV."
        }
        val failDelta = if (chemistry == PackChemistry.niMH) 80 else 150
        val warnDelta = if (chemistry == PackChemistry.niMH) 40 else 50
        if (imbalance >= failDelta) {
            level = 2
            reasons += "Cell $weak is low. Imbalance is $imbalance mV."
        } else if (imbalance >= warnDelta) {
            level = maxOf(level, 1)
            reasons += "Imbalance is $imbalance mV. Worth watching above $warnDelta mV."
        }
        if (temperatureC != null) {
            if (temperatureC >= 60) {
                level = 2
                reasons += "Pack temperature is ${"%.1f".format(temperatureC)} °C."
            } else if (temperatureC >= 45) {
                level = maxOf(level, 1)
                reasons += "Pack temperature is ${"%.1f".format(temperatureC)} °C."
            }
        }
        if (sagMv != null && sagMv >= 250) {
            level = 2
            reasons += "Loaded sag is $sagMv mV."
        } else if (sagMv != null && sagMv >= 120) {
            level = maxOf(level, 1)
            reasons += "Loaded sag is $sagMv mV."
        }
        if (cycles != null && cycles >= 800) {
            level = maxOf(level, 1)
            reasons += "Cycle estimate is ${"%.1f".format(cycles)}."
        }
        if (overheat != null && overheat >= 15) {
            level = 2
            reasons += "$overheat overheat events on the tool."
        } else if (overheat != null && overheat >= 3) {
            level = maxOf(level, 1)
            reasons += "$overheat overheat events."
        }
        if (lowVoltageEvents != null && lowVoltageEvents >= 8) {
            level = maxOf(level, 1)
            reasons += "$lowVoltageEvents low-voltage events."
        }
        if (lowVoltageCharges != null && lowVoltageCharges >= 5) {
            level = maxOf(level, 1)
            reasons += "$lowVoltageCharges charges started with a cell under 2.5 V."
        }
        if (level == 0) {
            reasons += if (imbalance < 30) "Cell spread is tight and the stress counters are quiet." else "Nothing crossed the bench thresholds."
        }
        val verdict = when (level) {
            2 -> BenchVerdict.fail
            1 -> BenchVerdict.warn
            else -> BenchVerdict.pass
        }
        return ScoreResult(verdict, reasons, imbalance, packV)
    }

    fun estimateResistanceMohm(sagMv: Int?, currentA: Double?): Double? {
        if (sagMv == null || currentA == null || currentA <= 0.2) return null
        return ((sagMv / currentA) * 10).roundToInt() / 10.0
    }

    fun chargeState(cellsMv: List<Int>, chemistry: PackChemistry): ChargeState {
        if (cellsMv.isEmpty()) return ChargeState.unknown
        val avg = cellsMv.average()
        if (avg >= chemistry.cellFullMv() - 40) return ChargeState.full
        if (avg <= chemistry.cellEmptyMv() + 40) return ChargeState.empty
        return ChargeState.idle
    }
}
