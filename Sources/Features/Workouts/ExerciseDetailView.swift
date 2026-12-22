import SwiftUI
import SwiftData
import Charts

struct ExerciseDetailView: View {
    let id: UUID
    @Environment(SessionController.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var editing: ExerciseDraft?
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            if let e = session.exercise(id) {
                LazyVStack(alignment: .leading, spacing: 14) {
                    header(e)
                    ExerciseHistoryContent(id: id, tracking: e.tracking)
                }
                .padding(Theme.gutter)
            } else {
                EmptyState(kind: .search, title: "Упражнение удалено", message: "Его подходы остались в истории тренировок.")
            }
        }
        .duneScreen()
        .navigationTitle(session.exercise(id)?.name ?? "Упражнение")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let e = session.exercise(id) {
                    Menu {
                        Button { editing = ExerciseDraft(e) } label: { Label("Изменить", systemImage: "pencil") }
                        Button { e.isArchived.toggle(); session.save() } label: {
                            Label(e.isArchived ? "Вернуть из архива" : "В архив", systemImage: "archivebox")
                        }
                        if e.isCustom {
                            Button(role: .destructive) { confirmDelete = true } label: { Label("Удалить", systemImage: "trash") }
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("Действия")
                }
            }
        }
        .duneSheet(item: $editing) { ExerciseEditorView(draft: $0) { _ in } }
        .confirmationDialog("Удалить упражнение?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    await session.deleteExercise(id)
                }
            }
        } message: { Text("Подходы останутся в истории под прежним названием, но выпадут из карты мышц. Чтобы сохранить всё, уберите его в архив.") }
    }

    private func header(_ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                let load = Dictionary(e.secondary.map { ($0, 0.4) }, uniquingKeysWith: { a, _ in a }).merging([e.primary: 1]) { _, b in b }
                MuscleMapIllustration(side: .front, load: load).frame(height: 180)
                MuscleMapIllustration(side: .back, load: load).frame(height: 180)
                VStack(alignment: .leading, spacing: 10) {
                    fact("Основная", e.primary.title)
                    if !e.secondary.isEmpty { fact("Помогают", e.secondary.map(\.title).joined(separator: ", ")) }
                    fact("Оборудование", e.equipment.title)
                }
                Spacer(minLength: 0)
            }
            if !e.notes.isEmpty { Text(e.notes).font(.subheadline).foregroundStyle(Theme.textSecondary) }
        }
        .duneCard()
    }

    private func fact(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(t).font(.caption).foregroundStyle(Theme.textSecondary)
            Text(v).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
        }
    }
}

/// Рекорды, график и прошлые подходы. Общая часть экрана упражнения и листа внутри тренировки.
struct ExerciseHistoryContent: View {
    let id: UUID
    let tracking: Tracking
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let points = index.snapshot.history[id] ?? []
        let unit = settings.unit
        if points.isEmpty {
            EmptyState(kind: .chart, title: "Истории пока нет", message: "Выполните упражнение, и здесь появятся график и рекорды.")
        } else {
            if let best = index.snapshot.bests[id] {
                HStack(alignment: .top, spacing: 12) {
                    if best.maxWeight > 0 {
                        Metric(title: "1ПМ", value: Fmt.weight1(best.oneRM, unit))
                        Metric(title: "Макс. вес", value: Fmt.weightU(best.maxWeight, unit))
                    } else {
                        Metric(title: tracking == .timed ? "Лучшее время" : "Макс. повторов", value: tracking == .timed ? "\(best.reps) с" : "\(best.reps)")
                    }
                    Metric(title: "Тренировок", value: "\(best.sessions)")
                }
                .duneCard()
            }
            MiniProgressChart(points: points, formula: settings.data.formula, unit: unit).duneCard()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(points.suffix(20).reversed()) { p in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(Fmt.dayYear(p.date)).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
                            Spacer()
                            if p.record.tonnage > 0 { Text(Fmt.tonnage(p.record.tonnage, unit)).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary) }
                        }
                        Text(p.record.summary(unit)).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    .padding(.vertical, 10)
                    if p.id != points.suffix(20).first?.id { Hairline() }
                }
            }
            .duneCard()
        }
    }
}

struct MiniProgressChart: View {
    private struct Dot: Identifiable { let id: UUID; let date: Date; let value: Double }
    private let dots: [Dot]
    private let title: String
    private let domain: ClosedRange<Double>
    @Environment(\.duneAccent) private var accent

    init(points: [ExercisePoint], formula: OneRMFormula, unit: WeightUnit) {
        let weighted = points.contains { $0.record.maxWeight > 0 && $0.record.tracking != .timed }
        dots = points.suffix(60).compactMap { p in
            let v = weighted ? unit.fromKg(p.record.bestOneRM(formula)) : Double(p.record.bestReps)
            return v > 0 ? Dot(id: p.id, date: p.date, value: v) : nil
        }
        title = weighted ? "Расчётный 1ПМ, \(unit.title)" : (points.last?.record.tracking == .timed ? "Лучшее время, с" : "Лучшие повторы")
        let lo = dots.map(\.value).min() ?? 0, hi = dots.map(\.value).max() ?? 1
        let pad = max(1, (hi - lo) * 0.15)
        domain = max(0, lo - pad)...(hi + pad)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.footnote).foregroundStyle(Theme.textSecondary)
            Chart(dots) { d in
                LineMark(x: .value("Дата", d.date), y: .value("Значение", d.value))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    .foregroundStyle(accent)
                PointMark(x: .value("Дата", d.date), y: .value("Значение", d.value))
                    .symbolSize(dots.count > 25 ? 0 : 26)
                    .foregroundStyle(accent)
            }
            .chartYScale(domain: domain)
            .duneAxes()
            .frame(height: 150)
        }
    }
}

extension View {
    /// Тихие оси: горизонтальная сетка и подписи вторичным цветом.
    func duneAxes(xCount: Int = 4) -> some View {
        self
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: xCount)) { value in
                    AxisValueLabel {
                        if let d = value.as(Date.self) { Text(Fmt.short(d)).font(.caption2).foregroundStyle(Theme.textSecondary) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7)).foregroundStyle(Theme.borderSubtle)
                    AxisValueLabel {
                        if let v = value.as(Double.self) { Text(Fmt.num(v, 1)).font(.caption2).monospacedDigit().foregroundStyle(Theme.textSecondary) }
                    }
                }
            }
    }
}

struct ExerciseHistorySheet: View {
    let id: UUID
    let name: String
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if let note = session.exercise(id)?.notes, !note.isEmpty {
                        Text(note).font(.subheadline).foregroundStyle(Theme.textSecondary).duneCard()
                    }
                    ExerciseHistoryContent(id: id, tracking: session.exercise(id)?.tracking ?? .weighted)
                }
                .padding(Theme.gutter)
            }
            .duneScreen()
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
