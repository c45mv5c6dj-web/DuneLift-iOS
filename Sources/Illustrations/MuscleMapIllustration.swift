import SwiftUI

enum BodySide: String, CaseIterable, Identifiable {
    case front, back
    var id: String { rawValue }
    var title: String { self == .front ? "Спереди" : "Сзади" }
}

/// Геометрия фигуры. Координаты правой половины: dx от оси тела и y в поле 160 × 408; левая половина зеркалится.
enum BodyGeometry {
    static let size = CGSize(width: 160, height: 408)
    typealias Raw = [(CGFloat, CGFloat)]

    static let outline: Raw = [
        (0, 44), (9, 45), (10, 55), (24, 63), (40, 67), (52, 77), (57, 96), (59, 118), (61, 140), (67, 160), (69, 180),
        (69, 201), (73, 214), (72, 228), (66, 237), (61, 228), (60, 205), (55, 182), (49, 150), (44, 126), (40, 108),
        (38, 126), (32, 150), (31, 168), (37, 190), (41, 212), (41, 240), (37, 272), (32, 298), (34, 316), (35, 334),
        (30, 362), (24, 384), (28, 397), (22, 404), (11, 403), (12, 386), (12, 352), (10, 322), (12, 302), (9, 286),
        (4, 246), (0, 214)
    ]

    private static let forearm: Raw = [(50, 146), (59, 143), (65, 160), (67, 180), (66, 199), (61, 199), (56, 180), (51, 163)]

    static func shapes(_ side: BodySide) -> [(Muscle, [Raw])] {
        switch side {
        case .front:
            return [
                (.upperBack, [[(10, 55), (17, 60), (26, 65), (14, 67), (5, 62)]]),
                (.delts, [[(28, 68), (40, 69), (51, 78), (55, 94), (51, 103), (45, 95), (39, 84), (31, 76)]]),
                (.chest, [[(2, 79), (13, 73), (27, 76), (37, 87), (41, 99), (36, 111), (22, 116), (8, 113), (2, 107)]]),
                (.biceps, [[(45, 104), (52, 106), (57, 118), (57, 132), (52, 142), (47, 134), (43, 119)]]),
                (.forearms, [forearm]),
                (.abs, [
                    [(2, 119), (14, 119), (14, 133), (2, 133)], [(2, 136), (14, 136), (14, 150), (2, 150)],
                    [(2, 153), (14, 153), (14, 168), (2, 168)], [(2, 171), (14, 171), (12, 190), (7, 201), (2, 205)],
                    [(18, 122), (35, 118), (34, 134), (29, 151), (29, 168), (32, 182), (21, 178), (17, 150)]
                ]),
                (.quads, [
                    [(21, 197), (30, 207), (31, 236), (28, 264), (23, 278), (18, 262), (15, 232), (17, 208)],
                    [(35, 205), (39, 224), (38, 250), (34, 278), (30, 286), (31, 262), (34, 235)],
                    [(12, 236), (15, 258), (21, 282), (17, 293), (12, 285), (9, 262)]
                ]),
                (.calves, [
                    [(27, 312), (32, 326), (32, 340), (27, 362), (24, 345), (24, 326)],
                    [(13, 316), (19, 326), (19, 346), (15, 362), (13, 345)]
                ])
            ]
        case .back:
            return [
                (.upperBack, [
                    [(1, 50), (8, 52), (12, 60), (32, 67), (25, 79), (20, 95), (11, 113), (1, 127)],
                    [(29, 79), (38, 90), (37, 97), (23, 96), (25, 86)]
                ]),
                (.delts, [[(34, 68), (43, 70), (52, 79), (55, 95), (50, 102), (43, 93), (36, 82)]]),
                (.lats, [[(21, 100), (37, 101), (39, 110), (37, 126), (31, 149), (22, 157), (10, 146), (5, 131), (13, 117)]]),
                (.triceps, [[(43, 101), (52, 104), (57, 116), (58, 132), (53, 141), (47, 133), (42, 116)]]),
                (.forearms, [forearm]),
                (.lowerBack, [[(1, 134), (9, 150), (20, 162), (27, 168), (24, 178), (12, 181), (1, 185)]]),
                (.glutes, [[(1, 189), (12, 184), (28, 183), (37, 196), (40, 212), (34, 224), (19, 227), (4, 221), (1, 210)]]),
                (.hamstrings, [
                    [(23, 231), (35, 229), (39, 244), (36, 270), (31, 292), (26, 282), (23, 256)],
                    [(7, 229), (19, 232), (20, 256), (20, 282), (14, 294), (11, 272), (7, 247)]
                ]),
                (.calves, [
                    [(23, 305), (31, 308), (34, 326), (31, 346), (25, 352), (23, 330)],
                    [(13, 305), (20, 305), (20, 330), (19, 350), (14, 345), (12, 325)],
                    [(15, 357), (27, 357), (23, 377), (17, 377)]
                ])
            ]
        }
    }

    static func path(_ raw: Raw, in rect: CGRect, mirrored: Bool, tension: CGFloat = 0.5) -> Path {
        let k = min(rect.width / size.width, rect.height / size.height)
        let cx = rect.midX, top = rect.midY - size.height * k / 2
        let pts = raw.map { CGPoint(x: cx + (mirrored ? -$0.0 : $0.0) * k, y: top + $0.1 * k) }
        return Path.spline(pts, closed: true, tension: tension)
    }

    static func body(in rect: CGRect) -> Path {
        let k = min(rect.width / size.width, rect.height / size.height)
        let cx = rect.midX, top = rect.midY - size.height * k / 2
        // Половины сплайна сшиваются по оси: контур обходит тело один раз.
        let right = outline.map { CGPoint(x: cx + $0.0 * k, y: top + $0.1 * k) }
        let left = outline.dropFirst().dropLast().reversed().map { CGPoint(x: cx - $0.0 * k, y: top + $0.1 * k) }
        var p = Path.spline(right + left, closed: true)
        p.addEllipse(in: CGRect(x: cx - 14.5 * k, y: top + 5 * k, width: 29 * k, height: 39 * k))
        return p
    }
}

struct MuscleZoneShape: Shape {
    let raws: [BodyGeometry.Raw]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for r in raws {
            p.addPath(BodyGeometry.path(r, in: rect, mirrored: false))
            p.addPath(BodyGeometry.path(r, in: rect, mirrored: true))
        }
        return p
    }
}

private struct BodyShape: Shape {
    func path(in rect: CGRect) -> Path { BodyGeometry.body(in: rect) }
}

/// Карта мышц: окраска по доле нагрузки 0…1, зона выбирается тапом.
struct MuscleMapIllustration: View {
    let side: BodySide
    let load: [Muscle: Double]
    var selected: Muscle?
    var onSelect: ((Muscle) -> Void)?
    @Environment(\.duneAccent) private var accent

    var body: some View {
        ZStack {
            BodyShape().fill(Theme.bgSecondary)
            BodyShape().stroke(Theme.borderSubtle, lineWidth: 1)
            ForEach(BodyGeometry.shapes(side), id: \.0) { muscle, raws in
                zone(muscle, MuscleZoneShape(raws: raws))
            }
        }
        .aspectRatio(BodyGeometry.size.width / BodyGeometry.size.height, contentMode: .fit)
        .accessibilityElement(children: onSelect == nil ? .ignore : .contain)
        .accessibilityLabel("Карта мышц, " + side.title.lowercased())
    }

    @ViewBuilder
    private func zone(_ muscle: Muscle, _ shape: MuscleZoneShape) -> some View {
        let isOn = selected == muscle
        let base = shape
            .fill(Self.fill(load[muscle] ?? 0, accent: accent))
            .overlay(shape.stroke(isOn ? Theme.textPrimary : Theme.bgSurface.opacity(0.9), lineWidth: isOn ? 2 : 0.8))
        if let onSelect {
            base
                .contentShape(shape)
                .onTapGesture { onSelect(muscle) }
                .accessibilityElement()
                .accessibilityLabel(muscle.title)
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { onSelect(muscle) }
        } else {
            base
        }
    }

    /// Пять ступеней одного тона: ступени читаются лучше плавного перехода.
    static func fill(_ value: Double, accent: Color) -> Color {
        switch value {
        case ..<0.01: return Theme.textTertiary.opacity(0.22)
        case ..<0.25: return accent.opacity(0.34)
        case ..<0.5: return accent.opacity(0.52)
        case ..<0.75: return accent.opacity(0.72)
        case ..<1: return accent.opacity(0.88)
        default: return accent
        }
    }
}

struct MuscleLegend: View {
    @Environment(\.duneAccent) private var accent
    var body: some View {
        HStack(spacing: 6) {
            Text("Меньше")
            ForEach([0.0, 0.1, 0.4, 0.6, 0.9, 1.0], id: \.self) { v in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(MuscleMapIllustration.fill(v, accent: accent))
                    .frame(width: 16, height: 10)
            }
            Text("Цель")
        }
        .font(.caption2)
        .foregroundStyle(Theme.textSecondary)
        .accessibilityHidden(true)
    }
}
