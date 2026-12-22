import SwiftUI
import Charts

struct MuscleRow: Identifiable {
    let muscle: Muscle
    let perWeek: Double
    let total: Double
    let goal: Int
    var id: String { muscle.rawValue }
    var share: Double { min(1, perWeek / Double(max(1, goal))) }
}

struct MusclesSection: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var days = 7
    @State private var rows: [MuscleRow] = []
    @State private var load: [Muscle: Double] = [:]
    @State private var selected: Muscle?

    private struct Key: Hashable { let days: Int; let count: Int; let last: UUID?; let goals: [String: Int] }

    var body: some View {
        VStack(spacing: 14) {
            DuneSegments(items: [(7, "7 дней"), (30, "30 дней"), (90, "90 дней")], selection: $days)
            HStack(spacing: 24) {
                map(.front)
                map(.back)
            }
            MuscleLegend()
            if selected == nil {
                Text("Коснитесь мышцы, чтобы увидеть подробности.").font(.footnote).foregroundStyle(Theme.textSecondary)
            }
        }
        .duneCard()
        .sensoryFeedback(.selection, trigger: selected)
        .task(id: Key(days: days, count: index.sessions.count, last: index.sessions.first?.id, goals: settings.data.muscleGoals)) { compute() }

        if let selected, let row = rows.first(where: { $0.muscle == selected }) {
            MuscleDetailCard(row: row, days: days) { self.selected = nil }
        }

        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Подходы в неделю", symbol: "chart.bar.xaxis") {
                NavigationLink { MuscleGoalsView() } label: { Text("Цели").font(.subheadline.weight(.medium)) }
            }
            MuscleBars(rows: rows)
            HStack(spacing: 14) {
                HStack(spacing: 6) { Rectangle().fill(Theme.textPrimary).frame(width: 2.5, height: 13); Text("личная цель") }
                Text("вторичная мышца считается за половину подхода")
            }
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
        }
        .duneCard()

        YearHeatmap()
    }

    private func map(_ side: BodySide) -> some View {
        VStack(spacing: 6) {
            MuscleMapIllustration(side: side, load: load, selected: selected) { m in
                withAnimation(.snappy(duration: 0.25)) { selected = selected == m ? nil : m }
            }
            .frame(maxHeight: 330)
            Text(side.title).font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func compute() {
        let sets = index.muscleSets(from: Calendar.dune.adding(days: -days, to: .now))
        let weeks = Double(days) / 7
        rows = Muscle.allCases.map { m in
            MuscleRow(muscle: m, perWeek: (sets[m] ?? 0) / weeks, total: sets[m] ?? 0, goal: settings.data.goal(for: m))
        }
        .sorted { $0.perWeek > $1.perWeek }
        load = Dictionary(rows.map { ($0.muscle, $0.share) }, uniquingKeysWith: { a, _ in a })
    }
}

private struct MuscleBars: View {
    let rows: [MuscleRow]
    var body: some View {
        let top = max(rows.map(\.perWeek).max() ?? 1, Double(rows.map(\.goal).max() ?? 1)) * 1.12
        Chart(rows) { r in
            BarMark(x: .value("Подходы", r.perWeek), y: .value("Мышца", r.muscle.title), height: .fixed(13))
                .cornerRadius(4)
                .foregroundStyle(r.muscle.group.color)
            BarMark(xStart: .value("Цель", Double(r.goal) - top * 0.004), xEnd: .value("Цель", Double(r.goal) + top * 0.004),
                    y: .value("Мышца", r.muscle.title), height: .fixed(21))
                .foregroundStyle(Theme.textPrimary)
        }
        .chartXScale(domain: 0...top)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7)).foregroundStyle(Theme.borderSubtle)
                AxisValueLabel(anchor: .top) { if let d = v.as(Double.self) { Text(Fmt.num(d, 0)).font(.caption2).foregroundStyle(Theme.textSecondary) } }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { v in
                AxisValueLabel { if let s = v.as(String.self) { Text(s).font(.caption).foregroundStyle(Theme.textPrimary) } }
            }
        }
        .padding(.trailing, 8)
        .frame(height: 400)
    }
}

private struct MuscleDetailCard: View {
    let row: MuscleRow
    let days: Int
    let onClose: () -> Void
    @Environment(TrainingIndex.self) private var index

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: row.muscle.title) { RoundIconButton(symbol: "xmark", label: "Закрыть", size: 30, action: onClose) }
            HStack(alignment: .top, spacing: 12) {
                Metric(title: "В неделю", value: Fmt.num(row.perWeek, 1), detail: "цель \(row.goal)")
                Metric(title: "За период", value: Fmt.num(row.total, 1), detail: "подходов")
                Metric(title: "Последний раз", value: last.map { Fmt.short($0) } ?? "–")
            }
            ProgressBar(value: row.share, color: row.muscle.group.color, height: 7)
            ForEach(top, id: \.id) { t in
                NavigationLink(value: ExerciseRoute(id: t.id)) {
                    HStack {
                        Text(t.name).font(.subheadline).foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text(Fmt.count(t.sets, "подход", "подхода", "подходов")).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 30)
                }
                .buttonStyle(DuneRowButton())
            }
        }
        .duneCard()
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var last: Date? {
        index.sessions.first { $0.muscles.contains(row.muscle) }?.date
    }

    private var top: [(id: UUID, name: String, sets: Int)] {
        let start = Calendar.dune.adding(days: -days, to: .now)
        var out: [UUID: (String, Int)] = [:]
        for s in index.sessions.prefix(while: { $0.date >= start }) {
            for e in s.exercises where e.primary == row.muscle || e.secondary.contains(row.muscle) {
                out[e.exerciseID] = (e.name, (out[e.exerciseID]?.1 ?? 0) + e.working.count)
            }
        }
        return out.map { (id: $0.key, name: $0.value.0, sets: $0.value.1) }.sorted { ($0.sets, $1.name) > ($1.sets, $0.name) }.prefix(5).map { $0 }
    }
}

/// 52 недели одним Canvas: сотни ячеек без сотен вью.
struct YearHeatmap: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(\.duneAccent) private var accent
    private let cell: CGFloat = 12, gap: CGFloat = 3

    var body: some View {
        let cal = Calendar.dune
        let first = cal.startOfWeek(cal.adding(days: -51 * 7, to: .now))
        let days = index.snapshot.days
        let peak = max(1, index.snapshot.peakDayTonnage)
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "52 недели", symbol: "square.grid.3x3") {
                Text(Fmt.count(index.sessions.prefix { $0.date >= first }.count, "тренировка", "тренировки", "тренировок"))
                    .font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Canvas { ctx, _ in
                    let now = Date.now
                    var month = -1
                    var lastLabel: CGFloat = -100
                    for w in 0..<52 {
                        let start = cal.adding(days: w * 7, to: first)
                        let x = CGFloat(w) * (cell + gap)
                        let m = cal.component(.month, from: start)
                        if m != month {
                            month = m
                            if x - lastLabel > 34 && w < 50 {
                                ctx.draw(Text(Fmt.monthShort(start)).font(.system(size: 10)).foregroundStyle(Theme.textSecondary), at: CGPoint(x: x, y: 6), anchor: .leading)
                                lastLabel = x
                            }
                        }
                        for d in 0..<7 {
                            let day = cal.adding(days: d, to: start)
                            if day > now { continue }
                            let rect = CGRect(x: x, y: 18 + CGFloat(d) * (cell + gap), width: cell, height: cell)
                            let color: Color
                            if let s = days[day] {
                                let level = (min(1, s.tonnage / peak) * 4).rounded(.up) / 4
                                color = accent.opacity(0.25 + 0.75 * max(0.25, level))
                            } else {
                                color = Theme.bgSecondary
                            }
                            ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(color))
                        }
                    }
                }
                .frame(width: 52 * (cell + gap), height: 18 + 7 * (cell + gap))
            }
            .defaultScrollAnchor(.trailing)
            .accessibilityLabel("Календарь тренировок за год")
        }
        .duneCard()
    }
}

struct MuscleGoalsView: View {
    @Environment(AppSettings.self) private var settings
    var body: some View {
        List {
            Section {
                ForEach(Muscle.allCases) { m in
                    let goal = settings.data.goal(for: m)
                    StepperRow(title: m.title, value: "\(goal)",
                               onMinus: { settings.data.muscleGoals[m.rawValue] = max(0, goal - 1) },
                               onPlus: { settings.data.muscleGoals[m.rawValue] = min(40, goal + 1) })
                }
                .listRowBackground(Theme.bgSurface)
            } footer: { Text("Рабочих подходов в неделю. Разминка не считается.") }
            Section {
                Button("Вернуть значения по умолчанию") { settings.data.muscleGoals = [:] }.listRowBackground(Theme.bgSurface)
            }
        }
        .duneForm()
        .navigationTitle("Цели подходов")
        .navigationBarTitleDisplayMode(.inline)
    }
}
