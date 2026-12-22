import SwiftUI

private enum HistoryMode: Hashable { case calendar, feed }

struct HistoryView: View {
    @Environment(TrainingIndex.self) private var index
    @State private var mode: HistoryMode = .calendar

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                DuneSegments(items: [(.calendar, "Календарь"), (.feed, "Лента")], selection: $mode)
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                if index.isReady && index.sessions.isEmpty {
                    ScrollView { EmptyState(kind: .history, title: "История пуста", message: "Здесь появятся завершённые тренировки.") }
                } else if mode == .calendar {
                    HistoryCalendar()
                } else {
                    HistoryFeed()
                }
            }
            .duneScreen()
            .navigationTitle("История")
            .navigationDestination(for: UUID.self) { WorkoutDetailView(id: $0) }
            .navigationDestination(for: ExerciseRoute.self) { ExerciseDetailView(id: $0.id) }
        }
    }
}

private struct HistoryCalendar: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var month = Calendar.dune.startOfMonth(.now)
    @State private var selected = Calendar.dune.startOfDay(for: .now)

    var body: some View {
        let cal = Calendar.dune
        let stat = index.snapshot.days[selected]
        ScrollView {
            LazyVStack(spacing: 14) {
                VStack(spacing: 12) {
                    HStack {
                        RoundIconButton(symbol: "chevron.left", label: "Предыдущий месяц") { shift(-1) }
                        Spacer()
                        Text(Fmt.month(month)).font(.serif(.title3)).foregroundStyle(Theme.textPrimary)
                        Spacer()
                        RoundIconButton(symbol: "chevron.right", label: "Следующий месяц") { shift(1) }
                            .disabled(month >= cal.startOfMonth(.now))
                            .opacity(month >= cal.startOfMonth(.now) ? 0.35 : 1)
                    }
                    MonthGrid(month: month, days: index.snapshot.days, peak: index.snapshot.peakDayTonnage, selected: selected) { selected = $0 }
                    Hairline()
                    monthTotals
                }
                .duneCard()
                SectionTitle(title: Fmt.fullDay(selected), detail: stat.map { Fmt.tonnage($0.tonnage, settings.unit) })
                if let stat {
                    ForEach(stat.sessions.compactMap { index.snapshot.byID[$0] }) { s in
                        NavigationLink(value: s.id) { SessionCard(session: s, unit: settings.unit) }.buttonStyle(DuneRowButton())
                    }
                } else {
                    Text("В этот день тренировок не было.").font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 8)
        }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private var monthTotals: some View {
        let end = Calendar.dune.date(byAdding: .month, value: 1, to: month) ?? month
        let list = index.sessions.filter { $0.date >= month && $0.date < end }
        return HStack(alignment: .top, spacing: 12) {
            Metric(title: "Тренировок", value: "\(list.count)")
            Metric(title: "Тоннаж", value: Fmt.tonnage(list.reduce(0) { $0 + $1.tonnage }, settings.unit))
            Metric(title: "Время", value: Fmt.duration(list.reduce(0) { $0 + $1.duration }))
        }
    }

    private func shift(_ n: Int) {
        guard let next = Calendar.dune.date(byAdding: .month, value: n, to: month) else { return }
        withAnimation(.snappy(duration: 0.25)) { month = next }
    }
}

private struct HistoryFeed: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var query = ""
    @State private var muscle: Muscle?
    @State private var exercise: (id: UUID, name: String)?
    @State private var choosing = false

    var body: some View {
        let groups = grouped
        ScrollView {
            LazyVStack(spacing: 12) {
                SearchField(prompt: "Тренировка, упражнение, заметка", text: $query).padding(.horizontal, Theme.gutter)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: exercise?.name ?? "Упражнение", symbol: exercise == nil ? "line.3.horizontal.decrease" : "xmark", isOn: exercise != nil) {
                            if exercise == nil { choosing = true } else { exercise = nil }
                        }
                        ForEach(Muscle.allCases) { m in Chip(title: m.title, isOn: muscle == m) { muscle = muscle == m ? nil : m } }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                if groups.isEmpty {
                    EmptyState(kind: .search, title: "Ничего не нашлось", message: "Измените запрос или снимите фильтры.")
                }
                ForEach(groups, id: \.0) { month, list in
                    SectionTitle(title: Fmt.month(month), detail: Fmt.count(list.count, "тренировка", "тренировки", "тренировок"))
                        .padding(.horizontal, Theme.gutter)
                    ForEach(list) { s in
                        NavigationLink(value: s.id) { SessionCard(session: s, unit: settings.unit) }
                            .buttonStyle(DuneRowButton())
                            .padding(.horizontal, Theme.gutter)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.immediately)
        .duneSheet(isPresented: $choosing) {
            ExercisePickerSheet(multiple: false) { if let e = $0.first { exercise = (e.uid, e.name) } }
        }
    }

    private var grouped: [(Date, [SessionRecord])] {
        let q = query.lowercased()
        let list = index.sessions.filter { s in
            if let exercise, !s.exercises.contains(where: { $0.exerciseID == exercise.id }) { return false }
            if let muscle, !s.muscles.contains(muscle) { return false }
            if q.isEmpty { return true }
            return s.name.lowercased().contains(q) || s.notes.lowercased().contains(q) || s.exercises.contains { $0.name.lowercased().contains(q) }
        }
        var out: [(Date, [SessionRecord])] = []
        for s in list {
            let m = Calendar.dune.startOfMonth(s.date)
            if out.last?.0 == m { out[out.count - 1].1.append(s) } else { out.append((m, [s])) }
        }
        return out
    }
}

struct SessionCard: View {
    let session: SessionRecord
    let unit: WeightUnit
    @Environment(TrainingIndex.self) private var index
    var body: some View {
        let records = index.snapshot.prs.lazy.filter { $0.sessionID == session.id }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.name).font(.serif(.headline)).foregroundStyle(Theme.textPrimary).lineLimit(2).multilineTextAlignment(.leading)
                    Text("\(Fmt.weekday(session.date)), \(Fmt.day(session.date)), \(Fmt.time(session.date))").font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                if records > 0 {
                    Label("\(records)", systemImage: "trophy.fill").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.series[3])
                        .accessibilityLabel(Fmt.count(records, "рекорд", "рекорда", "рекордов"))
                }
            }
            HStack(spacing: 14) {
                Label(Fmt.duration(session.duration), systemImage: "clock")
                Label(Fmt.tonnage(session.tonnage, unit), systemImage: "scalemass")
                Label("\(session.workingSets)", systemImage: "list.number")
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    ForEach(groups) { g in Circle().fill(g.color).frame(width: 8, height: 8) }
                }
                .accessibilityLabel(groups.map(\.title).joined(separator: ", "))
            }
            .font(.footnote)
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(Theme.textSecondary)
        }
        .duneCard(padding: 14)
    }
    private var groups: [MuscleGroup] { MuscleGroup.allCases.filter { g in session.muscles.contains { $0.group == g } } }
}
