import Foundation

enum PackChemistry: String, Codable, CaseIterable, Identifiable {
    case liIon
    case liFePO4
    case niMH

    var id: String { rawValue }

    var label: String {
        switch self {
        case .liIon: return "Li-Ion"
        case .liFePO4: return "LiFePO4"
        case .niMH: return "NiMH"
        }
    }

    var cellFullMv: Int {
        switch self {
        case .liIon: return 4200
        case .liFePO4: return 3650
        case .niMH: return 1450
        }
    }

    var cellEmptyMv: Int {
        switch self {
        case .liIon: return 3000
        case .liFePO4: return 2800
        case .niMH: return 1000
        }
    }

    var cellFloorMv: Int {
        switch self {
        case .liIon: return 2500
        case .liFePO4: return 2500
        case .niMH: return 900
        }
    }
}

enum PackProfile: String, Codable, CaseIterable, Identifiable {
    case m18
    case generic3s
    case generic4s
    case generic5s
    case generic6s
    case generic10s
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .m18: return "M18 18V / 5S"
        case .generic3s: return "Generic 3S"
        case .generic4s: return "Generic 4S"
        case .generic5s: return "Generic 5S"
        case .generic6s: return "Generic 6S"
        case .generic10s: return "Generic 10S"
        case .custom: return "Custom cell count"
        }
    }

    var defaultCellCount: Int {
        switch self {
        case .m18, .generic5s: return 5
        case .generic3s: return 3
        case .generic4s: return 4
        case .generic6s: return 6
        case .generic10s: return 10
        case .custom: return 4
        }
    }
}

enum ChargeState: String, Codable, CaseIterable, Identifiable {
    case unknown
    case charging
    case discharging
    case idle
    case full
    case empty

    var id: String { rawValue }

    var label: String {
        switch self {
        case .unknown: return "Unknown"
        case .charging: return "Charging"
        case .discharging: return "Discharging"
        case .idle: return "Idle"
        case .full: return "Full"
        case .empty: return "Empty"
        }
    }
}

enum BenchVerdict: String, Codable {
    case pass
    case warn
    case fail

    var label: String {
        switch self {
        case .pass: return "Pass"
        case .warn: return "Watch"
        case .fail: return "Fail"
        }
    }

    static func fromLegacy(_ value: String?) -> BenchVerdict {
        switch (value ?? "").lowercased() {
        case "serviceable", "pass": return .pass
        case "watch", "warn": return .warn
        case "retire", "fail": return .fail
        default: return .warn
        }
    }

    var legacyName: String {
        switch self {
        case .pass: return "serviceable"
        case .warn: return "watch"
        case .fail: return "retire"
        }
    }
}

struct PackReading: Codable, Identifiable, Equatable {
    var id: String
    var atIso: String
    var atLabel: String
    var cellsMv: [Int]
    var packV: Double?
    var imbalanceMv: Int?
    var temperatureC: Double?
    var cycles: Double?
    var dischargeAh: Double?
    var totalCharges: Int?
    var sagMv: Int?
    var internalResistanceMohm: Double?
    var chargeState: ChargeState
    var verdict: BenchVerdict
    var reasons: [String]
    var demo: Bool
    var note: String?
    var typeCode: Int?
    var typeName: String?
    var eSerial: Int?
}

struct BenchSample: Codable, Identifiable, Equatable {
    var id: String
    var tSec: Double
    var packV: Double
    var currentA: Double
    var temperatureC: Double?
    var cellsMv: [Int]?
}

struct BenchLog: Codable, Identifiable, Equatable {
    var id: String
    var kind: String
    var startedAtIso: String
    var title: String
    var samples: [BenchSample]
}

struct NamedPack: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var chemistry: PackChemistry
    var profile: PackProfile
    var cellCount: Int
    var nominalAh: Double
    var eSerial: Int?
    var typeCode: Int?
    var typeName: String
    var note: String?
    var createdAt: String
    var updatedAt: String
    var readings: [PackReading]
    var benchLogs: [BenchLog]

    var latest: PackReading? { readings.first }
}

struct PackLibraryFile: Codable {
    var app: String
    var exportedAt: String
    var batteries: [NamedPack]
}

enum PackName {
    static func clean(_ input: String) throws -> String {
        let name = input.replacingOccurrences(of: "[\\u0000-\\u001f]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let clipped = String(name.prefix(40))
        if clipped.isEmpty { throw PackError.emptyName }
        return clipped
    }
}

enum PackError: LocalizedError {
    case emptyName
    case badImport(String)

    var errorDescription: String? {
        switch self {
        case .emptyName: return "Give the battery a name."
        case .badImport(let message): return message
        }
    }
}
