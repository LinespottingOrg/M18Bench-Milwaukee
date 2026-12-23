import SwiftUI

enum BenchTheme {
    static let bg = Color(red: 0.078, green: 0.071, blue: 0.071)
    static let surface = Color(red: 0.118, green: 0.110, blue: 0.106)
    static let line = Color(red: 0.220, green: 0.204, blue: 0.196)
    static let text = Color(red: 0.925, green: 0.910, blue: 0.886)
    static let muted = Color(red: 0.620, green: 0.596, blue: 0.565)
    static let accent = Color(red: 0.843, green: 0.149, blue: 0.118)
    static let pass = Color(red: 0.420, green: 0.725, blue: 0.455)
    static let warn = Color(red: 0.910, green: 0.690, blue: 0.275)
    static let fail = Color(red: 0.843, green: 0.220, blue: 0.196)

    static func verdictColor(_ verdict: BenchVerdict) -> Color {
        switch verdict {
        case .pass: return pass
        case .warn: return warn
        case .fail: return fail
        }
    }
}

struct BenchCard<Content: View>: View {
    var content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BenchTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(BenchTheme.line, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
