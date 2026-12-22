import SwiftUI

/// Гриф с блинами одной стороны, крупно: так видно, что вешать.
struct BarbellVisualView: View {
    let plates: [Double]
    let unit: WeightUnit

    static func color(_ plate: Double, unit: WeightUnit) -> Color {
        let kg = unit == .kg ? plate : plate * WeightUnit.kgPerLb
        switch kg {
        case 22...: return Color(light: 0xB8472A, dark: 0xD45B32)
        case 18..<22: return Color(light: 0x3F6482, dark: 0x6189A8)
        case 13..<18: return Color(light: 0xB37E2E, dark: 0xD49E48)
        case 8..<13: return Color(light: 0x4F7550, dark: 0x76A377)
        case 4..<8: return Color(light: 0xF6EFE7, dark: 0xD9CBB8)
        case 2..<4: return Color(light: 0x7E607A, dark: 0x9C7C97)
        default: return Color(light: 0x8D7C6E, dark: 0x8D7C6E)
        }
    }

    private static func height(_ plate: Double, unit: WeightUnit) -> CGFloat {
        let kg = unit == .kg ? plate : plate * WeightUnit.kgPerLb
        switch kg {
        case 18...: return 1.0
        case 13..<18: return 0.86
        case 8..<13: return 0.72
        case 4..<8: return 0.54
        case 2..<4: return 0.42
        default: return 0.32
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let mid = size.height / 2
            let metal = Color(light: 0xA89A8C, dark: 0x8D7C6E)
            // Гриф, упорная втулка и посадочная часть
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: mid - 4, width: size.width * 0.2, height: 8), cornerRadius: 2), with: .color(metal))
            ctx.fill(Path(roundedRect: CGRect(x: size.width * 0.18, y: mid - 15, width: 9, height: 30), cornerRadius: 3), with: .color(metal))
            ctx.fill(Path(roundedRect: CGRect(x: size.width * 0.2, y: mid - 7.5, width: size.width * 0.8 - 2, height: 15), cornerRadius: 4), with: .color(metal.opacity(0.75)))

            let start = size.width * 0.18 + 13
            let available = size.width - start - 34
            let count = CGFloat(max(plates.count, 1))
            let width = min(26, available / count - 3)
            var x = start
            for plate in plates {
                let h = Self.height(plate, unit: unit) * (size.height - 6)
                let rect = CGRect(x: x, y: mid - h / 2, width: width, height: h)
                let shape = Path(roundedRect: rect, cornerRadius: min(6, width / 3))
                ctx.fill(shape, with: .color(Self.color(plate, unit: unit)))
                ctx.stroke(shape, with: .color(Theme.textPrimary.opacity(0.22)), lineWidth: 1)
                x += width + 3
            }
            if !plates.isEmpty {
                ctx.fill(Path(roundedRect: CGRect(x: x + 2, y: mid - 13, width: 11, height: 26), cornerRadius: 3), with: .color(Theme.textSecondary))
            }
        }
        .frame(height: 140)
        .accessibilityLabel(plates.isEmpty ? "Пустой гриф" : "На сторону: " + plates.map { Fmt.num($0, 2) }.joined(separator: ", "))
    }
}
