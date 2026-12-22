import SwiftUI
import Charts

enum StrengthMetric: String, CaseIterable, Identifiable {
    case oneRM, maxWeight, tonnage, reps
    var id: String { rawValue }
    var title: String {
        switch self {
        case .oneRM: return "1ПМ"
        case .maxWeight: return "Макс. вес"
        case .tonnage: return "Тоннаж"
        case .reps: return "Повторения"
        }
    }
}

struct TimePoint: Identifiable, Equatable {
    var id: Date { date }
    let date: Date
    let value: Double
}

/// Всё, что рисуют графики силы. Считается один раз на смену параметров.
struct StrengthModel {
    var points: [TimePoint] = []
    var domain: ClosedRange<Double> = 0...1
    var strengthChange: [TimePoint] = []
    var bodyChange: [TimePoint] = []
    var relative: [TimePoint] = []

    static func make(history: [ExercisePoint], body: [BodyPoint], metric: StrengthMetric, period: Period, formula: OneRMFormula, unit: WeightUnit) -> StrengthModel {
        var m = StrengthModel()
        let start = period.start()
        let list = history.filter { $0.date >= start }
        m.points = list.compactMap { p in
            let v: Double
            switch metric {
            case .oneRM: v = unit.fromKg(p.record.bestOneRM(formula))
            case .maxWeight: v = unit.fromKg(p.record.maxWeight)
            case .tonnage: v = unit.fromKg(p.record.tonnage)
            case .reps: v = Double(p.record.totalReps)
            }
            return v > 0 ? TimePoint(date: p.date, value: v) : nil
        }
        if let lo = m.points.map(\.value).min(), let hi = m.points.map(\.value).max() {
            let pad = max((hi - lo) * 0.15, hi * 0.02, 0.5)
            m.domain = max(0, lo - pad)...(hi + pad)
        }

        let rms = list.map { TimePoint(date: $0.date, value: $0.record.bestOneRM(formula)) }.filter { $0.value > 0 }
        guard let first = rms.first, let last = rms.last, rms.count > 1 else { return m }
        m.strengthChange = rms.map { TimePoint(date: $0.date, value: ($0.value / first.value - 1) * 100) }
        let weights = body.filter { $0.date >= first.date && $0.date <= last.date }
        if let base = weights.first?.ema, base > 0 {
            m.bodyChange = weights.map { TimePoint(date: $0.date, value: ($0.ema / base - 1) * 100) }
        }
        m.relative = rms.compactMap { p in
            guard let w = body.last(where: { $0.date <= p.date })?.ema ?? body.first?.ema, w > 0 else { return nil }
            return TimePoint(date: p.date, value: p.value / w)
        }
        return m
    }
}

struct StrengthSection: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @Environment(SessionController.self) private var session
    @AppStorage("analytics.exercise") private var stored = ""
    @State private var metric: StrengthMetric = .oneRM
    @State private var period: Period = .m3
    @State private var model = StrengthModel()
    @State private var choosing = false

    private struct Key: Hashable {
        let id: UUID?; let metric: StrengthMetric; let period: Period; let count: Int; let last: UUID?; let body: Int; let unit: WeightUnit; let formula: OneRMFormula
    }

    private var exerciseID: UUID? {
        if let id = UUID(uuidString: stored), index.snapshot.history[id] != nil { return id }
        let history = index.snapshot.history
        for slug in ["bench-press", "back-squat", "deadlift"] where history[ExerciseSeed.id(slug)] != nil { return ExerciseSeed.id(slug) }
        return history.max { ($0.value.count, $1.key.uuidString) < ($1.value.count, $0.key.uuidString) }?.key
    }

    var body: some View {
        if let id = exerciseID {
            let name = session.exercise(id)?.name ?? index.snapshot.history[id]?.last?.record.name ?? "Упражнение"
            Button { choosing = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Упражнение").font(.caption).foregroundStyle(Theme.textSecondary)
                        Text(name).font(.serif(.title3)).foregroundStyle(Theme.textPrimary).multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                }
                .duneCard(padding: 14)
            }
            .buttonStyle(DuneRowButton())

            VStack(alignment: .leading, spacing: 14) {
                DuneSegments(items: Period.allCases.map { ($0, $0.title) }, selection: $period)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(StrengthMetric.allCases) { m in Chip(title: m.title, isOn: metric == m) { metric = m } } }
                }
                ScrubChart(points: model.points, domain: model.domain, unit: metric == .reps ? "повт" : settings.unit.title, bars: metric == .tonnage || metric == .reps)
            }
            .duneCard()
            .task(id: Key(id: id, metric: metric, period: period, count: index.sessions.count, last: index.sessions.first?.id, body: index.body.count, unit: settings.unit, formula: settings.data.formula)) {
                model = StrengthModel.make(history: index.snapshot.history[id] ?? [], body: index.body, metric: metric, period: period, formula: settings.data.formula, unit: settings.unit)
            }
            .duneSheet(isPresented: $choosing) {
                TrainedExercisePicker(selected: id) { stored = $0.uuidString }
            }

            if model.strengthChange.count > 1 { StrengthVersusBody(model: model) }
            if model.relative.count > 1 { RelativeStrengthCard(points: model.relative) }
        } else {
            EmptyState(kind: .chart, title: "Графиков пока нет", message: "Они появятся после первой завершённой тренировки.")
        }
    }
}

/// Список только тех упражнений, по которым есть данные.
private struct TrainedExercisePicker: View {
    let selected: UUID
    let onPick: (UUID) -> Void
    @Environment(TrainingIndex.self) private var index
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let list = index.snapshot.history.compactMap { id, pts in pts.last.map { (id: id, name: $0.record.name, count: pts.count) } }
            .filter { query.isEmpty || $0.name.lowercased().contains(query.lowercased()) }
            .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
        NavigationStack {
            List(list, id: \.id) { row in
                Button { onPick(row.id); dismiss() } label: {
                    HStack {
                        Text(row.name).foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("\(row.count)").monospacedDigit().foregroundStyle(Theme.textSecondary)
                        if row.id == selected { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                }
                .listRowBackground(Theme.bgSurface)
            }
            .duneForm()
            .searchable(text: $query, prompt: "Название")
            .navigationTitle("Упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

/// График с курсором: ведите пальцем, значение показано над графиком.
struct ScrubChart: View {
    let points: [TimePoint]
    let domain: ClosedRange<Double>
    let unit: String
    var bars = false
    @State private var picked: Date?
    @Environment(\.duneAccent) private var accent

    private var active: TimePoint? {
        guard let picked else { return nil }
        return points.min { abs($0.date.timeIntervalSince(picked)) < abs($1.date.timeIntervalSince(picked)) }
    }

    var body: some View {
        if points.isEmpty {
            Text("За этот период данных нет. Выберите период длиннее.").font(.subheadline).foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                headline
                chart
            }
            .sensoryFeedback(.selection, trigger: active?.date)
        }
    }

    private var headline: some View {
        let shown = active ?? points[points.count - 1]
        let change = shown.value - points[0].value
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(Fmt.num(shown.value, 1)) \(unit)").font(.serif(.title2)).monospacedDigit().foregroundStyle(Theme.textPrimary)
            if points.count > 1 { Text("\(Fmt.signed(change)) с начала периода").font(.caption).monospacedDigit().foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.8) }
            Spacer(minLength: 4)
            Text(Fmt.short(shown.date)).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
        }
    }

    private var chart: some View {
        Chart {
            if bars {
                ForEach(points) { p in
                    BarMark(x: .value("Дата", p.date, unit: .day), y: .value("Значение", p.value), width: .fixed(barWidth))
                        .cornerRadius(3)
                        .foregroundStyle(accent.opacity(active == nil || active == p ? 1 : 0.4))
                }
            } else {
                ForEach(points) { p in
                    LineMark(x: .value("Дата", p.date), y: .value("Значение", p.value))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(accent)
                }
                if points.count <= 30 {
                    ForEach(points) { p in
                        PointMark(x: .value("Дата", p.date), y: .value("Значение", p.value)).symbolSize(22).foregroundStyle(accent)
                    }
                }
            }
            if let active {
                RuleMark(x: .value("Дата", active.date, unit: bars ? .day : .second))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Theme.textSecondary.opacity(bars ? 0 : 1))
                if !bars {
                    PointMark(x: .value("Дата", active.date), y: .value("Значение", active.value)).symbolSize(90).foregroundStyle(accent)
                }
            }
        }
        .chartYScale(domain: bars ? 0...domain.upperBound : domain)
        .chartXSelection(value: $picked)
        .duneAxes()
        .frame(height: 220)
    }

    private var barWidth: CGFloat { points.count > 60 ? 3 : (points.count > 25 ? 6 : 11) }
}

private struct StrengthVersusBody: View {
    let model: StrengthModel
    @Environment(\.duneAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Вес тела и сила", symbol: "arrow.up.right")
            HStack(spacing: 16) {
                legend("Сила, 1ПМ", accent, model.strengthChange.last?.value)
                legend("Вес тела", Theme.series[2], model.bodyChange.last?.value)
            }
            Chart {
                RuleMark(y: .value("Старт", 0)).lineStyle(StrokeStyle(lineWidth: 1)).foregroundStyle(Theme.textTertiary)
                ForEach(model.strengthChange) { p in
                    LineMark(x: .value("Дата", p.date), y: .value("Изменение", p.value), series: .value("Ряд", "Сила"))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .foregroundStyle(accent)
                }
                ForEach(model.bodyChange) { p in
                    LineMark(x: .value("Дата", p.date), y: .value("Изменение", p.value), series: .value("Ряд", "Вес"))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .foregroundStyle(Theme.series[2])
                }
            }
            .duneAxes()
            .frame(height: 180)
            Text("Изменение в процентах от начала периода: так оба ряда читаются по одной шкале.").font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .duneCard()
    }

    private func legend(_ title: String, _ color: Color, _ value: Double?) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 4)
            Text(title).font(.footnote).foregroundStyle(Theme.textSecondary)
            if let value { Text(Fmt.signed(value) + " %").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary) }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RelativeStrengthCard: View {
    let points: [TimePoint]
    @Environment(\.duneAccent) private var accent
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Относительная сила", symbol: "scalemass")
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("×" + Fmt.num(points.last?.value ?? 0, 2)).font(.serif(.title)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                    Text("1ПМ к весу тела").font(.caption).foregroundStyle(Theme.textSecondary)
                    Text("в начале ×" + Fmt.num(points.first?.value ?? 0, 2)).font(.caption).monospacedDigit().foregroundStyle(Theme.textSecondary)
                }
                .fixedSize()
                Sparkline(values: points.map(\.value), color: accent).frame(height: 64)
            }
        }
        .duneCard()
    }
}
