import Foundation

enum HealthEngine {
    static func score(
        cellsMv: [Int],
        chemistry: PackChemistry,
        temperatureC: Double?,
        cycles: Double?,
        sagMv: Int?,
        overheat: Int? = nil,
        lowVoltageEvents: Int? = nil,
        lowVoltageCharges: Int? = nil
    ) -> (verdict: BenchVerdict, reasons: [String], imbalanceMv: Int?, packV: Double?) {
        guard !cellsMv.isEmpty else {
            return (.warn, ["Cell voltages did not come back, so this is not a verdict."], nil, nil)
        }

        let minMv = cellsMv.min() ?? 0
        let maxMv = cellsMv.max() ?? 0
        let imbalance = maxMv - minMv
        let packV = (Double(cellsMv.reduce(0, +)) / 1000.0 * 100).rounded() / 100
        let weak = (cellsMv.firstIndex(of: minMv) ?? 0) + 1
        var level = 0
        var reasons: [String] = []

        if cellsMv.contains(where: { $0 < chemistry.cellFloorMv }) {
            level = 2
            reasons.append("Cell \(weak) is under \(chemistry.cellFloorMv) mV.")
        }

        let failDelta = chemistry == .niMH ? 80 : 150
        let warnDelta = chemistry == .niMH ? 40 : 50
        if imbalance >= failDelta {
            level = 2
            reasons.append("Cell \(weak) is low. Imbalance is \(imbalance) mV.")
        } else if imbalance >= warnDelta {
            level = max(level, 1)
            reasons.append("Imbalance is \(imbalance) mV. Worth watching above \(warnDelta) mV.")
        }

        if let temperatureC {
            if temperatureC >= 60 {
                level = 2
                reasons.append(String(format: "Pack temperature is %.1f °C.", temperatureC))
            } else if temperatureC >= 45 {
                level = max(level, 1)
                reasons.append(String(format: "Pack temperature is %.1f °C.", temperatureC))
            }
        }

        if let sagMv, sagMv >= 250 {
            level = 2
            reasons.append("Loaded sag is \(sagMv) mV.")
        } else if let sagMv, sagMv >= 120 {
            level = max(level, 1)
            reasons.append("Loaded sag is \(sagMv) mV.")
        }

        if let cycles, cycles >= 800 {
            level = max(level, 1)
            reasons.append(String(format: "Cycle estimate is %.1f.", cycles))
        }

        if let overheat, overheat >= 15 {
            level = 2
            reasons.append("\(overheat) overheat events on the tool.")
        } else if let overheat, overheat >= 3 {
            level = max(level, 1)
            reasons.append("\(overheat) overheat events.")
        }

        if let lowVoltageEvents, lowVoltageEvents >= 8 {
            level = max(level, 1)
            reasons.append("\(lowVoltageEvents) low-voltage events.")
        }
        if let lowVoltageCharges, lowVoltageCharges >= 5 {
            level = max(level, 1)
            reasons.append("\(lowVoltageCharges) charges started with a cell under 2.5 V.")
        }

        if level == 0 {
            reasons.append(
                imbalance < 30
                    ? "Cell spread is tight and the stress counters are quiet."
                    : "Nothing crossed the bench thresholds."
            )
        }

        let verdict: BenchVerdict = level == 2 ? .fail : level == 1 ? .warn : .pass
        return (verdict, reasons, imbalance, packV)
    }

    static func estimateResistanceMohm(sagMv: Int?, currentA: Double?) -> Double? {
        guard let sagMv, let currentA, currentA > 0.2 else { return nil }
        return (Double(sagMv) / currentA * 10).rounded() / 10
    }

    static func chargeState(cellsMv: [Int], chemistry: PackChemistry) -> ChargeState {
        guard !cellsMv.isEmpty else { return .unknown }
        let avg = cellsMv.reduce(0, +) / cellsMv.count
        if avg >= chemistry.cellFullMv - 40 { return .full }
        if avg <= chemistry.cellEmptyMv + 40 { return .empty }
        return .idle
    }
}
