import SwiftUI
import UIKit

/// Карточка рекорда для шаринга. Рисуется через ImageRenderer, поэтому тема и акцент передаются явно.
struct PRCelebrationCard: View {
    let title: String
    let value: String
    let caption: String
    let badge: String
    let date: Date

    var body: some View {
        ZStack(alignment: .topLeading) {
            DuneHeaderIllustration(sun: UnitPoint(x: 0.76, y: 0.60), sunScale: 0.32)
            VStack(alignment: .leading, spacing: 8) {
                Label(badge, systemImage: "trophy.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(value)
                    .font(.serif(size: 54, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(title).font(.serif(.title3)).foregroundStyle(Theme.textPrimary).lineLimit(2)
                Text(caption).font(.subheadline).monospacedDigit().foregroundStyle(Theme.textSecondary)
                Spacer()
                HStack {
                    Text("DuneLift").font(.serif(.headline))
                    Spacer()
                    Text(Fmt.dayYear(date)).font(.footnote).monospacedDigit()
                }
                .foregroundStyle(Color(hex: 0xF6EFE7))
            }
            .padding(24)
        }
        .frame(width: 360, height: 440)
        .clipped()
    }
}

/// Итоги тренировки одной картинкой.
struct WorkoutShareCard: View {
    let summary: SessionSummary
    let unit: WeightUnit

    var body: some View {
        let r = summary.record
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                DuneHeaderIllustration().frame(height: 170)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(.serif(.title2, weight: .bold)).lineLimit(2)
                    Text(Fmt.fullDay(r.date)).font(.subheadline)
                }
                .foregroundStyle(Color(hex: 0xF6EFE7))
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [Color(hex: 0x1D1713).opacity(0), Color(hex: 0x1D1713).opacity(0.72)], startPoint: .top, endPoint: .bottom))
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Тоннаж", value: Fmt.tonnage(r.tonnage, unit))
                    Metric(title: "Подходы", value: "\(r.workingSets)")
                    Metric(title: "Время", value: Fmt.duration(r.duration))
                }
                Hairline()
                ForEach(r.exercises.prefix(8)) { e in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(e.name).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                        Spacer(minLength: 6)
                        if summary.prs.contains(where: { $0.exerciseID == e.exerciseID }) {
                            Image(systemName: "trophy.fill").font(.caption2).foregroundStyle(Theme.series[3])
                        }
                        Text(Self.best(e, unit: unit)).font(.subheadline).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                }
                Hairline()
                Text("DuneLift").font(.serif(.subheadline)).foregroundStyle(Theme.textSecondary)
            }
            .padding(18)
        }
        .frame(width: 380)
        .background(Theme.bgSurface)
    }

    private static func best(_ e: ExerciseRecord, unit: WeightUnit) -> String {
        let n = e.working.count
        guard let top = e.working.max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) else { return "" }
        if e.tracking == .timed { return "\(n) × \(top.reps) с" }
        return top.weight > 0 ? "\(n) × \(Fmt.weightU(top.weight, unit)) × \(top.reps)" : "\(n) × \(top.reps)"
    }
}

@MainActor
enum CardRenderer {
    static func image<V: View>(_ view: V, scheme: ColorScheme, accent: Color, scale: CGFloat = 3) -> UIImage? {
        let renderer = ImageRenderer(content:
            view
                .environment(\.colorScheme, scheme)
                .environment(\.duneAccent, accent)
                .environment(\.locale, .dune)
        )
        renderer.scale = scale
        return renderer.uiImage
    }

    static func file(_ image: UIImage?, name: String) -> ShareFile? {
        guard let data = image?.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png")
        do { try data.write(to: url, options: .atomic) } catch { return nil }
        return ShareFile(url: url, image: image)
    }
}

/// Карточка для шаринга: PNG готовится, когда кнопка появляется на экране.
struct ShareCardButton<Card: View>: View {
    let title: String
    /// Данные карточки: при их изменении картинка рисуется заново.
    let key: AnyHashable
    let card: Card
    @Environment(\.colorScheme) private var scheme
    @Environment(\.duneAccent) private var accent
    @State private var file: ShareFile?

    var body: some View {
        ShareFileLink(title: title, file: file)
            .task(id: [key, AnyHashable(scheme)]) {
                file = CardRenderer.file(CardRenderer.image(card, scheme: scheme, accent: accent), name: "DuneLift-\(UUID().uuidString.prefix(6))")
            }
    }
}

/// ShareLink, пока файла нет, показывает неактивную кнопку того же вида.
struct ShareFileLink: View {
    let title: String
    let file: ShareFile?
    var body: some View {
        if let file {
            ShareLink(item: file.url, preview: SharePreview("DuneLift", image: file.preview)) { label }
        } else {
            Button {} label: { label }.disabled(true)
        }
    }
    private var label: some View { Label(title, systemImage: "square.and.arrow.up") }
}

struct ShareFile: Identifiable {
    let url: URL
    var image: UIImage?
    var id: URL { url }
    var preview: Image { image.map(Image.init(uiImage:)) ?? Image(systemName: "photo") }
}

/// Системное меню для файлов, которые создаются по нажатию (JSON и CSV).
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
