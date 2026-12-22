import SwiftUI

/// Шапка главной: день и ночь по теме, слои с параллаксом. Сдвиг считает visualEffect, body при скролле не пересчитывается.
struct DuneHeaderIllustration: View {
    var sun = UnitPoint(x: 0.76, y: 0.42)
    var sunScale: CGFloat = 0.40
    @Environment(\.colorScheme) private var scheme
    @Environment(\.duneAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let layers: [(points: [(CGFloat, CGFloat)], day: UInt32, night: UInt32, speed: CGFloat)] = [
        ([(-0.1, 0.62), (0.22, 0.52), (0.58, 0.66), (0.86, 0.55), (1.1, 0.62)], 0xE9CDA6, 0x3A2A22, 0.34),
        ([(-0.1, 0.70), (0.30, 0.76), (0.68, 0.60), (1.1, 0.74)], 0xDDB083, 0x2F211A, 0.24),
        ([(-0.1, 0.80), (0.24, 0.70), (0.62, 0.84), (1.1, 0.74)], 0xC98C5D, 0x261A15, 0.14),
        ([(-0.1, 0.90), (0.42, 0.95), (0.80, 0.84), (1.1, 0.90)], 0xA9673F, 0x1C1410, 0.05)
    ]

    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (0.08, 0.20, 1.6), (0.17, 0.36, 1.1), (0.26, 0.14, 1.3), (0.37, 0.29, 1.0), (0.46, 0.12, 1.7), (0.55, 0.34, 1.1),
        (0.62, 0.19, 1.2), (0.90, 0.13, 1.5), (0.94, 0.38, 1.0), (0.13, 0.48, 0.9), (0.33, 0.44, 0.9), (0.70, 0.44, 1.0)
    ]

    var body: some View {
        let night = scheme == .dark
        GeometryReader { g in
            let size = g.size
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: night ? [Color(hex: 0x15100E), Color(hex: 0x33231C)] : [Color(hex: 0xF8EFE1), Color(hex: 0xF1D3AC)],
                    startPoint: .top, endPoint: .bottom
                )
                // Небо продолжено вверх: при оттягивании скролла не видно края.
                .padding(.top, -size.height)

                if night {
                    Canvas { ctx, s in
                        for (x, y, r) in Self.stars {
                            ctx.fill(Path(ellipseIn: CGRect(x: x * s.width - r, y: y * s.height - r, width: r * 2, height: r * 2)),
                                     with: .color(Color(hex: 0xF6EFE7).opacity(0.35 + 0.3 * Double(r - 0.9))))
                        }
                    }
                    .modifier(Parallax(speed: 0.5, enabled: !reduceMotion))
                }

                luminary(night: night, size: size)
                    .modifier(Parallax(speed: 0.46, enabled: !reduceMotion))

                ForEach(Self.layers.indices, id: \.self) { i in
                    let layer = Self.layers[i]
                    DuneShape(layer.points)
                        .fill(Color(hex: night ? layer.night : layer.day))
                        .frame(width: size.width, height: size.height)
                        .modifier(Parallax(speed: layer.speed, enabled: !reduceMotion))
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func luminary(night: Bool, size: CGSize) -> some View {
        let d = min(size.width, size.height) * sunScale
        ZStack {
            if night {
                Circle().fill(Color(hex: 0xF0E2CC)).frame(width: d * 0.62, height: d * 0.62)
                    .mask {
                        ZStack {
                            Rectangle()
                            Circle().frame(width: d * 0.56, height: d * 0.56).offset(x: -d * 0.16, y: -d * 0.07).blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
            } else {
                Circle().fill(accent.opacity(0.16)).frame(width: d * 1.42, height: d * 1.42)
                Circle().fill(accent).frame(width: d, height: d)
            }
        }
        .frame(width: d * 1.42, height: d * 1.42)
        .offset(x: size.width * sun.x - d * 0.71, y: size.height * sun.y - d * 0.71)
    }
}

private struct Parallax: ViewModifier {
    let speed: CGFloat
    let enabled: Bool
    func body(content: Content) -> some View {
        content.visualEffect { effect, proxy in
            let y = proxy.frame(in: .scrollView(axis: .vertical)).minY
            return effect.offset(y: enabled ? -y * speed : 0)
        }
    }
}
