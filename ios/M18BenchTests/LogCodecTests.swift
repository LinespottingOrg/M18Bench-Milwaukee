import XCTest
@testable import M18Bench

final class LogCodecTests: XCTestCase {
    func testCSVRoundTripKeepsQuotedName() throws {
        var packs = SamplePacks.all()
        packs[0].name = "Saw, bay"
        let csv = LogCodec.exportCSV(packs)
        XCTAssertTrue(csv.contains("\"Saw, bay\""))
        let parsed = try LogCodec.parseCSV(csv)
        XCTAssertEqual(parsed.first?.name, "Saw, bay")
        XCTAssertEqual(parsed.first?.latest?.cellsMv.count, 5)
    }

    func testLegacyJSONImport() throws {
        let json = """
        {"app":"M18 Bench","batteries":[{"id":"b-1","name":"Van pack","eSerial":4242,"typeCode":40,"typeName":"5Ah XC","createdAt":"2026-10-20T01:02:03.000Z","updatedAt":"2026-10-20T01:02:03.000Z","reads":[{"id":"r-1","at":"later","atIso":"2026-10-20T01:02:03.000Z","report":{"demo":false,"readAtIso":"2026-10-20T01:02:03.000Z","readAtLabel":"later","verdict":"serviceable","reasons":["Cell spread is tight."],"typeCode":40,"typeName":"5Ah XC","eSerial":4242,"cellsMv":[4100,4102,4098,4101,4099],"packV":20.5,"imbalanceMv":4,"thermistorC":22,"cycles":2.5,"dischargeAh":12.5,"totalCharges":40,"note":"saw, bay"},"rows":[]}]}]}
        """
        let packs = try LogCodec.parseJSON(Data(json.utf8))
        XCTAssertEqual(packs.first?.name, "Van pack")
        XCTAssertEqual(packs.first?.eSerial, 4242)
        XCTAssertEqual(packs.first?.latest?.verdict, .pass)
    }

    func testEmptyNameRejected() {
        XCTAssertThrowsError(try PackName.clean("   "))
    }
}
