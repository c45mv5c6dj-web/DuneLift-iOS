import SwiftUI

struct WorkoutSummaryView: View {
    let summary: SessionSummary
    @Environment(SessionController.self) private var session
    @Environment(AppSettings.self) private var settings
    @State private var naming = false
    @State private var templateName = ""
    @State private var saved = false
    @State private var sharePR: PRRecord?

    var body: some View {
        let r = summary.record
        let unit = settings.unit
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ZStack(alignment: .topLeading) {
                        DuneHeaderIllustration(sun: UnitPoint(x: 0.80, y: 0.50), sunScale: 0.36)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Готово").font(.serif(.largeTitle, weight: .bold)).foregroundStyle(Theme.textPrimary)
                            Text(r.name).font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(1)
                        }
                        .padding(18)
                    }
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.borderSubtle, lineWidth: 1))

                    VStack(spacing: 14) {
                        HStack(alignment: .top, spacing: 12) {
                            Metric(title: "Тоннаж", value: Fmt.tonnage(r.tonnage, unit), detail: change(r.tonnage, summary.previous?.tonnage))
                            Metric(title: "Подходы", value: "\(r.workingSets)", detail: summary.previous.map { "было \($0.workingSets)" })
                            Metric(title: "Время", value: Fmt.duration(r.duration), detail: summary.previous.map { "было \(Fmt.duration($0.duration))" })
                        }
                        Text(comparison).font(.footnote).foregroundStyle(Theme.textSecondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .duneCard()

                    if !summary.prs.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            CardHeader(title: "Рекорды", symbol: "trophy") {
                                Text("\(summary.prs.count)").font(.serif(.headline)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                            }
                            ForEach(summary.prs) { pr in
                                HStack {
                                    PRRow(pr: pr, unit: unit)
                                    RoundIconButton(symbol: "square.and.arrow.up", label: "Поделиться рекордом", size: 34) { sharePR = pr }
                                }
                            }
                        }
                        .duneCard()
                    }

                    ExerciseResultsCard(record: r, unit: unit)

                    HStack(spacing: 10) {
                        Button { templateName = r.name; naming = true } label: {
                            Label(saved ? "Сохранено" : "В шаблоны", systemImage: saved ? "checkmark" : "square.stack")
                        }
                        .buttonStyle(DuneSecondaryButton())
                        .disabled(saved)
                        ShareCardButton(title: "Картинка", key: r, card: WorkoutShareCard(summary: summary, unit: unit))
                            .buttonStyle(DuneSecondaryButton())
                    }
                }
                .padding(Theme.gutter)
            }
            .duneScreen()
            .safeAreaInset(edge: .bottom) {
                Button("Закрыть") { session.closeSummary() }
                    .buttonStyle(DunePrimaryButton())
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 10)
                    .background(Theme.bgPrimary)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .alert("Сохранить как шаблон", isPresented: $naming) {
            TextField("Название", text: $templateName)
            Button("Отмена", role: .cancel) {}
            Button("Сохранить") {
                session.saveTemplate(from: r, name: templateName.isEmpty ? r.name : templateName)
                saved = true
            }
        }
        .duneSheet(item: $sharePR) { PRShareSheet(pr: $0) }
        .sensoryFeedback(.success, trigger: saved)
    }

    private func change(_ now: Double, _ before: Double?) -> String? {
        guard let before, before > 0 else { return nil }
        return Fmt.signed((now / before - 1) * 100, 1) + " %"
    }

    private var comparison: String {
        guard let p = summary.previous else { return "Первая тренировка этого типа: сравнение появится в следующий раз." }
        return "Сравнение с такой же тренировкой, \(Fmt.relativeDay(p.date))."
    }
}

struct ExerciseResultsCard: View {
    let record: SessionRecord
    let unit: WeightUnit
    @Environment(TrainingIndex.self) private var index
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(record.exercises) { e in
                HStack(alignment: .top, spacing: 12) {
                    Capsule().fill(e.primary.group.color).frame(width: 4, height: 34)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(e.name).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
                        Text(e.summary(unit)).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 6)
                    if let pr = index.snapshot.prs.first(where: { $0.id == e.id }) { PRBadge(kinds: pr.kinds) }
                }
                .padding(.vertical, 10)
                if e.id != record.exercises.last?.id { Hairline() }
            }
        }
        .padding(.vertical, -8)
        .duneCard()
    }
}

struct PRShareSheet: View {
    let pr: PRRecord
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    var body: some View {
        let card = PRCelebrationCard(title: pr.name, value: value, caption: caption, badge: "Рекорд: " + (pr.kinds.first?.title ?? ""), date: pr.date)
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    card.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    ShareCardButton(title: "Поделиться", key: pr, card: card).buttonStyle(DunePrimaryButton()).frame(maxWidth: 360)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
            .duneScreen()
            .navigationTitle("Карточка рекорда")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
    }

    private var value: String {
        if pr.tracking == .timed { return "\(pr.reps) с" }
        if pr.weight == 0 { return Fmt.count(pr.reps, "повтор", "повтора", "повторов") }
        return pr.kinds.first == .oneRM ? Fmt.weight1(pr.oneRM, settings.unit) : Fmt.weightU(pr.weight, settings.unit)
    }

    private var caption: String {
        guard pr.weight > 0 else { return "лучший результат в упражнении" }
        let base = "\(Fmt.weightU(pr.weight, settings.unit)) × \(pr.reps)"
        return pr.previousOneRM > 0 ? base + ", прошлый 1ПМ \(Fmt.weight1(pr.previousOneRM, settings.unit))" : base
    }
}
