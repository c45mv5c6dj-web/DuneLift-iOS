import SwiftUI
import UIKit

struct WallpaperStyle: Equatable {
    var night = false
    var accent: AccentChoice = .terracotta
    var sunX = 0.68
    var sunY = 0.52
    var sunSize = 0.42
    /// Для домашнего экрана: дюны ниже и мягче, иконки не теряются.
    var calm = false
}

/// Обои без времени и подписей. Рисуются в точках, экспортируются в пикселях экрана.
struct DuneWallpaper: View {
    let style: WallpaperStyle

    private static let day: [UInt32] = [0xE7C79C, 0xD9A777, 0xC07F50, 0x9A5733, 0x643420]
    private static let night: [UInt32] = [0x3B2A21, 0x31221B, 0x271B15, 0x1D1410, 0x130D0A]
    private static let ridges: [[(CGFloat, CGFloat)]] = [
        [(0, 0.60), (0.30, 0.555), (0.66, 0.625), (1, 0.565)],
        [(0, 0.665), (0.36, 0.70), (0.74, 0.615), (1, 0.665)],
        [(0, 0.725), (0.28, 0.685), (0.66, 0.765), (1, 0.70)],
        [(0, 0.80), (0.42, 0.835), (0.80, 0.765), (1, 0.80)],
        [(0, 0.90), (0.34, 0.865), (0.70, 0.93), (1, 0.875)]
    ]

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let d = w * style.sunSize * (style.calm ? 0.8 : 1)
            let shift: CGFloat = style.calm ? 0.05 : 0
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: style.night ? [Color(hex: 0x120E0C), Color(hex: 0x3A271E)] : [Color(hex: 0xF7EEDF), Color(hex: 0xEFCDA2)],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.7))
                Circle().fill(sun.opacity(0.16)).frame(width: d * 1.4, height: d * 1.4).offset(x: w * style.sunX - d * 0.7, y: h * (style.sunY + shift) - d * 0.7)
                Circle().fill(sun).frame(width: d, height: d).offset(x: w * style.sunX - d * 0.5, y: h * (style.sunY + shift) - d * 0.5)
                ForEach(Self.ridges.indices, id: \.self) { i in
                    DuneShape(Self.ridges[i].map { ($0.0, $0.1 + shift) })
                        .fill(Color(hex: style.night ? Self.night[i] : Self.day[i]))
                        .frame(width: w, height: h)
                }
                if style.calm {
                    (style.night ? Color(hex: 0x120E0C) : Color(hex: 0xF5EFE6)).opacity(style.night ? 0.28 : 0.30)
                }
            }
            .frame(width: w, height: h)
        }
        .environment(\.colorScheme, style.night ? .dark : .light)
    }

    private var sun: Color {
        style.accent.color
    }
}

struct WallpaperGeneratorView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(AppSettings.self) private var settings
    @State private var style = WallpaperStyle()
    @State private var file: ShareFile?

    var body: some View {
        let size = UIScreen.main.bounds.size
        ScrollView {
            VStack(spacing: 16) {
                DuneWallpaper(style: style)
                    .aspectRatio(size.width / size.height, contentMode: .fit)
                    .frame(height: 400)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.borderSubtle, lineWidth: 1))
                VStack(alignment: .leading, spacing: 14) {
                    DuneSegments(items: [(false, "День"), (true, "Ночь")], selection: $style.night)
                    DuneSegments(items: [(false, "Экран блокировки"), (true, "Домашний")], selection: $style.calm)
                    HStack {
                        Text("Солнце").foregroundStyle(Theme.textPrimary)
                        Spacer()
                        ForEach(AccentChoice.allCases) { a in
                            Button { style.accent = a } label: {
                                Circle().fill(a.color).frame(width: 28, height: 28).padding(4)
                                    .overlay { if style.accent == a { Circle().strokeBorder(a.color, lineWidth: 1.5) } }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(a.title)
                        }
                    }
                    slider("Влево и вправо", $style.sunX, 0.1...0.9)
                    slider("Высота", $style.sunY, 0.36...0.62, reversed: true)
                    slider("Размер", $style.sunSize, 0.2...0.7)
                }
                .duneCard()
                ShareFileLink(title: "Сохранить или отправить", file: file)
                    .buttonStyle(DunePrimaryButton())
                Text("Картинка подогнана под экран этого iPhone. В меню выберите «Сохранить изображение», затем поставьте обои в приложении Фото.")
                    .font(.footnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(Theme.gutter)
        }
        .duneScreen()
        .navigationTitle("Обои Dune")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            style.night = scheme == .dark
            style.accent = settings.data.accent
        }
        .task(id: style) {
            // Полный размер рисуется после паузы, а не на каждый шаг ползунка.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            file = CardRenderer.file(render(size), name: style.calm ? "Dune-Home" : "Dune-Lock")
        }
    }

    private func render(_ size: CGSize) -> UIImage? {
        let r = ImageRenderer(content: DuneWallpaper(style: style).frame(width: size.width, height: size.height))
        r.scale = UIScreen.main.nativeScale
        r.isOpaque = true
        return r.uiImage
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, reversed: Bool = false) -> some View {
        HStack(spacing: 14) {
            Text(title).font(.subheadline).foregroundStyle(Theme.textSecondary).frame(width: 120, alignment: .leading)
            Slider(value: reversed ? Binding(get: { range.lowerBound + range.upperBound - value.wrappedValue }, set: { value.wrappedValue = range.lowerBound + range.upperBound - $0 }) : value, in: range)
                .accessibilityLabel(title)
        }
    }
}
