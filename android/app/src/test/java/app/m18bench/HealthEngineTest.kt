package app.m18bench

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class HealthEngineTest {
    @Test
    fun tightCellsPass() {
        val result = HealthEngine.score(listOf(4118, 4124, 4110, 4122, 4108), PackChemistry.liIon, 22.0, 84.0, 40)
        assertEquals(BenchVerdict.pass, result.verdict)
        assertEquals(16, result.imbalanceMv)
    }

    @Test
    fun saggingCellFails() {
        val result = HealthEngine.score(listOf(4100, 4090, 3880, 4088, 4070), PackChemistry.liIon, 36.5, 75.0, 280)
        assertEquals(BenchVerdict.fail, result.verdict)
        assertTrue((result.imbalanceMv ?: 0) >= 150)
    }

    @Test
    fun csvRoundTripKeepsQuotedName() {
        val packs = SamplePacks.all().toMutableList()
        packs[0] = packs[0].copy(name = "Saw, bay")
        val csv = LogCodec.exportCsv(packs)
        assertTrue(csv.contains("\"Saw, bay\""))
        val parsed = LogCodec.parseCsv(csv)
        assertEquals("Saw, bay", parsed.first().name)
        assertEquals(5, parsed.first().latest?.cellsMv?.size)
    }

    @Test
    fun legacyJsonImport() {
        val json = """
        {"app":"M18 Bench","batteries":[{"id":"b-1","name":"Van pack","eSerial":4242,"typeCode":40,"typeName":"5Ah XC","createdAt":"2026-10-20T01:02:03.000Z","updatedAt":"2026-10-20T01:02:03.000Z","reads":[{"id":"r-1","at":"later","atIso":"2026-10-20T01:02:03.000Z","report":{"demo":false,"readAtIso":"2026-10-20T01:02:03.000Z","readAtLabel":"later","verdict":"serviceable","reasons":["Cell spread is tight."],"typeCode":40,"typeName":"5Ah XC","eSerial":4242,"cellsMv":[4100,4102,4098,4101,4099],"packV":20.5,"imbalanceMv":4,"thermistorC":22,"cycles":2.5,"dischargeAh":12.5,"totalCharges":40,"note":"saw, bay"},"rows":[]}]}]}
        """.trimIndent()
        val packs = LogCodec.parseJson(json)
        assertEquals("Van pack", packs.first().name)
        assertEquals(4242, packs.first().eSerial)
        assertEquals(BenchVerdict.pass, packs.first().latest?.verdict)
    }
}
