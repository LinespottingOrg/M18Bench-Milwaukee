import XCTest
@testable import M18Bench

final class HealthEngineTests: XCTestCase {
    func testTightCellsPass() {
        let result = HealthEngine.score(
            cellsMv: [4118, 4124, 4110, 4122, 4108],
            chemistry: .liIon,
            temperatureC: 22,
            cycles: 84,
            sagMv: 40
        )
        XCTAssertEqual(result.verdict, .pass)
        XCTAssertEqual(result.imbalanceMv, 16)
    }

    func testSaggingCellFails() {
        let result = HealthEngine.score(
            cellsMv: [4100, 4090, 3880, 4088, 4070],
            chemistry: .liIon,
            temperatureC: 36.5,
            cycles: 75,
            sagMv: 280
        )
        XCTAssertEqual(result.verdict, .fail)
        XCTAssertGreaterThanOrEqual(result.imbalanceMv ?? 0, 150)
    }

    func testLifePO4UsesOwnFloor() {
        let result = HealthEngine.score(
            cellsMv: [3320, 3314, 3328, 3318],
            chemistry: .liFePO4,
            temperatureC: 21,
            cycles: 120,
            sagMv: 30
        )
        XCTAssertEqual(result.verdict, .pass)
    }
}
