import SwiftUI

struct BodyWeightCard: View {
    @Binding var showSheet: Bool
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index
    @Environment(\.duneAccent) private var accent

    var body: some View {
        let unit = settings.unit
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Вес тела", symbol: "scalemass") {
                RoundIconButton(symbol: "plus", label: "Добавить вес", size: 34, filled: true) { showSheet = true }
            }
            if let last = index.body.last {
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Fmt.weight1(last.ema, unit)).font(.serif(.title)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                        Text("среднее за 7 дней").font(.caption).foregroundStyle(Theme.textSecondary)
                        if let d = delta { Text(d).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Theme.textSecondary) }
                    }
                    .fixedSize()
                    Sparkline(values: index.body.suffix(40).map(\.ema), color: accent).frame(height: 62)
                }
            } else {
                Text("Запишите первый вес: через неделю появится сглаженный тренд.").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
        }
        .duneCard()
    }

    private var delta: String? {
        guard let last = index.body.last, let old = index.bodyWeight(at: Calendar.dune.adding(days: -30, to: last.date)), index.body.count > 5 else { return nil }
        return "\(Fmt.signed(settings.unit.fromKg(last.ema - old))) \(settings.unit.title) за 30 дней"
    }
}

struct WeeklyCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index
    @Environment(\.duneAccent) private var accent

    var body: some View {
        let cal = Calendar.dune
        let start = cal.startOfWeek(.now)
        let week = index.week(.now)
        let previous = index.week(cal.adding(days: -3, to: start))
        let goal = settings.data.weeklyGoal
        let streak = index.streak(goal: goal)
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Недельный прогресс", symbol: "chart.bar") {
                if streak > 0 {
                    Label(Fmt.count(streak, "неделя", "недели", "недель"), systemImage: "flame")
                        .font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(accent)
                        .accessibilityLabel("Серия: " + Fmt.count(streak, "неделя", "недели", "недель"))
                }
            }
            HStack(spacing: 16) {
                ZStack {
                    ProgressRing(value: Double(week.sessions) / Double(max(1, goal)))
                    VStack(spacing: 0) {
                        Text("\(week.sessions)").font(.serif(.title2)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                        Text("из \(goal)").font(.caption2).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(width: 84, height: 84)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Тренировок на неделе: \(week.sessions) из \(goal)")
                Metric(title: "Тоннаж", value: Fmt.tonnage(week.tonnage, settings.unit), detail: compare(week.tonnage, previous.tonnage))
                Metric(title: "Подходы", value: "\(week.sets)", detail: "на прошлой \(previous.sets)")
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let day = cal.adding(days: i, to: start)
                    let done = index.snapshot.days[day] != nil
                    VStack(spacing: 6) {
                        Text(Fmt.weekday(day)).font(.caption2).foregroundStyle(cal.isDateInToday(day) ? Theme.textPrimary : Theme.textTertiary)
                        Circle()
                            .fill(done ? accent : Theme.bgSecondary)
                            .frame(width: 22, height: 22)
                            .overlay { if done { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.onAccent) } }
                            .overlay { if cal.isDateInToday(day) { Circle().strokeBorder(accent, lineWidth: 1.5) } }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
        .duneCard()
    }

    private func compare(_ now: Double, _ before: Double) -> String {
        guard before > 0 else { return "прошлой недели нет" }
        return "\(Fmt.signed((now / before - 1) * 100, 0)) % к прошлой"
    }
}

struct MusclesCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index
    @Environment(Router.self) private var router
    @State private var load: [Muscle: Double] = [:]
    @State private var lagging: [Muscle] = []

    var body: some View {
        Button {
            router.analytics = .muscles
            router.tab = .analytics
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Мышцы за 7 дней", symbol: "figure.arms.open") {
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                }
                HStack(spacing: 14) {
                    MuscleMapIllustration(side: .front, load: load).frame(height: 190)
                    MuscleMapIllustration(side: .back, load: load).frame(height: 190)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lagging.isEmpty ? "Все цели закрыты" : "Дальше всего от цели")
                            .font(.caption).foregroundStyle(Theme.textSecondary)
                        ForEach(lagging) { m in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.title).font(.footnote.weight(.medium)).foregroundStyle(Theme.textPrimary).lineLimit(1).minimumScaleFactor(0.8)
                                ProgressBar(value: load[m] ?? 0, color: m.group.color, height: 5)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .duneCard()
        }
        .buttonStyle(DuneRowButton())
        .task(id: Key(count: index.sessions.count, last: index.sessions.first?.id, goals: settings.data.muscleGoals)) { compute() }
    }

    private struct Key: Hashable { let count: Int; let last: UUID?; let goals: [String: Int] }

    private func compute() {
        let sets = index.muscleSets(from: Calendar.dune.adding(days: -7, to: .now))
        var out: [Muscle: Double] = [:]
        for m in Muscle.allCases { out[m] = min(1, (sets[m] ?? 0) / Double(max(1, settings.data.goal(for: m)))) }
        load = out
        lagging = Array(Muscle.allCases.filter { (out[$0] ?? 0) < 1 }.sorted { (out[$0] ?? 0) < (out[$1] ?? 0) }.prefix(4))
    }
}

struct RecordsCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Последние рекорды", symbol: "trophy")
            if index.snapshot.prs.isEmpty {
                Text("Рекорды появятся со второй тренировки с тем же упражнением.").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            ForEach(index.snapshot.prs.prefix(3)) { pr in
                NavigationLink(value: ExerciseRoute(id: pr.exerciseID)) { PRRow(pr: pr, unit: settings.unit) }
                    .buttonStyle(DuneRowButton())
                if pr.id != index.snapshot.prs.prefix(3).last?.id { Hairline() }
            }
        }
        .duneCard()
    }
}

struct PRRow: View {
    let pr: PRRecord
    let unit: WeightUnit
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(pr.name).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                HStack(spacing: 8) {
                    PRBadge(kinds: pr.kinds)
                    Text(Fmt.relativeDay(pr.date)).font(.caption).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 8)
            Text(value).font(.serif(.title3)).monospacedDigit().foregroundStyle(Theme.textPrimary).lineLimit(1)
        }
    }
    private var value: String {
        if pr.tracking == .timed { return "\(pr.reps) с" }
        return pr.weight > 0 ? "\(Fmt.weight(pr.weight, unit)) × \(pr.reps)" : "\(pr.reps) повт"
    }
}

struct CalendarCard: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(Router.self) private var router
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: Fmt.month(.now), symbol: "calendar") {
                Text(Fmt.count(count, "тренировка", "тренировки", "тренировок")).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
            }
            MonthGrid(month: .now, days: index.snapshot.days, peak: index.snapshot.peakDayTonnage, selected: nil) { _ in router.tab = .history }
        }
        .duneCard()
    }
    private var count: Int {
        let start = Calendar.dune.startOfMonth(.now)
        return index.sessions.prefix { $0.date >= start }.count
    }
}

/// Сетка месяца: насыщенность по тоннажу дня.
struct MonthGrid: View {
    let month: Date
    let days: [Date: DayStat]
    let peak: Double
    let selected: Date?
    let onSelect: (Date) -> Void
    @Environment(\.duneAccent) private var accent

    var body: some View {
        let cal = Calendar.dune
        let start = cal.startOfMonth(month)
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let lead = (cal.component(.weekday, from: start) + 5) % 7
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) {
                    Text($0).font(.caption2).foregroundStyle(Theme.textTertiary).frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<((lead + count + 6) / 7), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { col in
                        let n = row * 7 + col - lead
                        if n >= 0 && n < count {
                            cell(cal.adding(days: n, to: start), number: n + 1)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: 38)
                        }
                    }
                }
            }
        }
    }

    private func cell(_ day: Date, number: Int) -> some View {
        let stat = days[day]
        let today = Calendar.dune.isDateInToday(day)
        let level = stat.map { 0.35 + 0.65 * min(1, $0.tonnage / max(1, peak)) } ?? 0
        return Button { onSelect(day) } label: {
            Text("\(number)")
                .font(.footnote.weight(stat != nil || today ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(level > 0.62 ? Color(hex: 0x1D1713) : Theme.textPrimary)
                .frame(width: 34, height: 34)
                .background { if stat != nil { Circle().fill(accent.opacity(level)) } }
                .overlay {
                    if selected == day { Circle().strokeBorder(Theme.textPrimary, lineWidth: 2) }
                    else if today { Circle().strokeBorder(accent, lineWidth: 1.5) }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Fmt.day(day) + (stat == nil ? "" : ", есть тренировка"))
    }
}
