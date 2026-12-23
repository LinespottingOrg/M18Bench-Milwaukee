package app.m18bench

import java.time.Instant

object SamplePacks {
    fun all(now: Instant = Instant.now()): List<NamedPack> = listOf(
        m18("sample-healthy", "Healthy 5Ah XC", 424, "5Ah XC (5s2p 18650) (>= Sep 2023)", 1842291, 5.0, listOf(4118, 4124, 4110, 4122, 4108), 22.0, 84.0, 420.0, 160, 40, "SITE VAN 2", now),
        m18("sample-tired", "Tired 8Ah HO", 107, "8Ah HO (5s2p 21700)", 662104, 8.0, listOf(4010, 3980, 3940, 3990, 3960), 28.5, 800.0, 6400.0, 260, 140, "HIRE FLEET", now, 6, 11, 7),
        m18("sample-sag", "Sagging 12Ah Forge", 384, "12Ah Forge (5s3p 21700 tabless)", 2201884, 12.0, listOf(4100, 4090, 3880, 4088, 4070), 36.5, 75.0, 900.0, 56, 280, "FORGE DEMO", now, 1, 1, 0),
        generic("sample-4s-liion", "Shop 4S Li-Ion", PackChemistry.liIon, PackProfile.generic4s, listOf(3988, 3994, 3979, 3985), 24.0, 42.0, 5.0, 55, now),
        generic("sample-lifepo4", "House 4S LiFePO4", PackChemistry.liFePO4, PackProfile.generic4s, listOf(3320, 3314, 3328, 3318), 21.0, 120.0, 20.0, 30, now),
        generic("sample-nimh", "Radio 8S NiMH", PackChemistry.niMH, PackProfile.custom, listOf(1288, 1294, 1279, 1285, 1290, 1282, 1287, 1291), 23.0, 60.0, 2.5, 35, now),
    )

    fun benchLog(pack: NamedPack, now: Instant = Instant.now()): BenchLog {
        val base = pack.latest?.packV ?: pack.cellCount * 3.7
        val samples = (0 until 12).map { i ->
            BenchSample(
                id = "${pack.id}-s$i",
                tSec = i * 30.0,
                packV = ((base - i * 0.04) * 100).toInt() / 100.0,
                currentA = if (pack.profile == PackProfile.m18) 18.0 + (i % 3) else 6.0,
                temperatureC = (pack.latest?.temperatureC ?: 24.0) + i * 0.15,
                cellsMv = pack.latest?.cellsMv,
            )
        }
        return BenchLog("${pack.id}-discharge", "discharge", now.minusSeconds(1800).toString(), "Sample discharge bench", samples)
    }

    private fun m18(
        id: String, name: String, typeCode: Int, typeName: String, serial: Int, ah: Double,
        cells: List<Int>, temp: Double, cycles: Double, dischargeAh: Double, charges: Int, sag: Int,
        note: String, now: Instant, overheat: Int = 0, lowVoltageEvents: Int = 0, lowVoltageCharges: Int = 0,
    ): NamedPack {
        val scored = HealthEngine.score(cells, PackChemistry.liIon, temp, cycles, sag, overheat, lowVoltageEvents, lowVoltageCharges)
        val stamp = now.toString()
        val reading = PackReading(
            id = "$id-r1", atIso = stamp, atLabel = "Sample data", cellsMv = cells, packV = scored.packV,
            imbalanceMv = scored.imbalanceMv, temperatureC = temp, cycles = cycles, dischargeAh = dischargeAh,
            totalCharges = charges, sagMv = sag, internalResistanceMohm = HealthEngine.estimateResistanceMohm(sag, 18.0),
            chargeState = HealthEngine.chargeState(cells, PackChemistry.liIon), verdict = scored.verdict,
            reasons = scored.reasons, demo = true, note = note, typeCode = typeCode, typeName = typeName, eSerial = serial,
        )
        val pack = NamedPack(id, name, PackChemistry.liIon, PackProfile.m18, 5, ah, serial, typeCode, typeName, note, stamp, stamp, listOf(reading), emptyList())
        return pack.copy(benchLogs = listOf(benchLog(pack, now)))
    }

    private fun generic(
        id: String, name: String, chemistry: PackChemistry, profile: PackProfile, cells: List<Int>,
        temp: Double, cycles: Double, ah: Double, sag: Int, now: Instant,
    ): NamedPack {
        val scored = HealthEngine.score(cells, chemistry, temp, cycles, sag)
        val stamp = now.toString()
        val typeName = "${chemistry.label()} ${cells.size}S"
        val reading = PackReading(
            id = "$id-r1", atIso = stamp, atLabel = "Sample data", cellsMv = cells, packV = scored.packV,
            imbalanceMv = scored.imbalanceMv, temperatureC = temp, cycles = cycles, dischargeAh = cycles * ah,
            totalCharges = cycles.toInt(), sagMv = sag, internalResistanceMohm = HealthEngine.estimateResistanceMohm(sag, 6.0),
            chargeState = HealthEngine.chargeState(cells, chemistry), verdict = scored.verdict, reasons = scored.reasons,
            demo = true, typeName = typeName,
        )
        val pack = NamedPack(id, name, chemistry, profile, cells.size, ah, null, null, typeName, null, stamp, stamp, listOf(reading), emptyList())
        return pack.copy(benchLogs = listOf(benchLog(pack, now)))
    }
}
