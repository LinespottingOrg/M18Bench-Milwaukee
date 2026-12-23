import SwiftUI

struct CellBalanceView: View {
    let cellsMv: [Int]
    let chemistry: PackChemistry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CELL BALANCE")
                    .font(.caption)
                    .tracking(1.2)
                    .foregroundStyle(BenchTheme.muted)
                Spacer()
                if let min = cellsMv.min(), let max = cellsMv.max() {
                    Text("Δ \(max - min) mV")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(BenchTheme.text)
                }
            }
            ForEach(Array(cellsMv.enumerated()), id: \.offset) { index, mv in
                HStack(spacing: 10) {
                    Text("C\(index + 1)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(BenchTheme.muted)
                        .frame(width: 28, alignment: .leading)
                    GeometryReader { geo in
                        let frac = fillFraction(mv)
                        ZStack(alignment: .leading) {
                            Capsule().fill(BenchTheme.line)
                            Capsule()
                                .fill(barColor(mv))
                                .frame(width: max(8, geo.size.width * frac))
                        }
                    }
                    .frame(height: 12)
                    Text("\(mv)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(BenchTheme.text)
                        .frame(width: 48, alignment: .trailing)
                }
            }
        }
    }

    private func fillFraction(_ mv: Int) -> CGFloat {
        let span = max(1, chemistry.cellFullMv - chemistry.cellEmptyMv)
        let value = min(max(mv - chemistry.cellEmptyMv, 0), span)
        return CGFloat(value) / CGFloat(span)
    }

    private func barColor(_ mv: Int) -> Color {
        if mv < chemistry.cellFloorMv { return BenchTheme.fail }
        if let min = cellsMv.min(), mv == min, (cellsMv.max() ?? mv) - mv >= 50 { return BenchTheme.warn }
        return BenchTheme.text
    }
}
