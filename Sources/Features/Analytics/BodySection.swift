import SwiftUI
import SwiftData
import Charts

struct BodySection: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var adding = false
    @State private var period: Period = .m3

    var body: some View {
        if index.body.isEmpty {
            EmptyState(kind: .body, title: "Вес ещё не записан", message: "Взвешивайтесь в одно и то же время: сглаженный тренд уберёт суточные скачки.") {
                Button("Добавить вес") { adding = true }.buttonStyle(DunePrimaryButton(compact: true))
            }
            .duneSheet(isPresented: $adding) { BodyWeightSheet() }
        } else {
            WeightChartCard(period: $period, adding: $adding)
                .duneSheet(isPresented: $adding) { BodyWeightSheet() }
            RecentWeights()
        }
        MeasuresCard()
    }
}

private struct WeightChartCard: View {
    @Binding var period: Period
    @Binding var adding: Bool
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @Environment(\.duneAccent) private var accent
    @State private var points: [BodyPoint] = []
    @State private var pace: Double?
    @State private var picked: Date?

    private struct Key: Hashable { let period: Period; let count: Int; let last: UUID?; let unit: WeightUnit }

    var body: some View {
        let unit = settings.unit
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Вес тела", symbol: "scalemass") {
                RoundIconButton(symbol: "plus", label: "Добавить вес", size: 34, filled: true) { adding = true }
            }
            DuneSegments(items: Period.allCases.map { ($0, $0.title) }, selection: $period)
            if let shown = active ?? points.last {
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Тренд", value: Fmt.weight1(shown.ema, unit), detail: Fmt.short(shown.date))
                    Metric(title: "Замер", value: Fmt.weight1(shown.weight, unit), detail: shown.note.isEmpty ? nil : shown.note)
                    Metric(title: "Темп", value: pace.map { Fmt.signed(unit.fromKg($0), 2) } ?? "–", detail: "\(unit.title)/нед за месяц")
                }
            }
            chart(unit)
            HStack(spacing: 14) {
                HStack(spacing: 6) { Circle().fill(Theme.textTertiary).frame(width: 6, height: 6); Text("замеры") }
                HStack(spacing: 6) { Capsule().fill(accent).frame(width: 14, height: 4); Text("среднее за 7 дней") }
                if settings.data.targetWeight != nil { HStack(spacing: 6) { Capsule().fill(Theme.series[1]).frame(width: 14, height: 3); Text("цель") } }
            }
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
        }
        .duneCard()
        .task(id: Key(period: period, count: index.body.count, last: index.body.last?.id, unit: unit)) {
            let start = period.start()
            points = index.body.filter { $0.date >= start }
            let month = Calendar.dune.adding(days: -30, to: index.body.last?.date ?? .now)
            pace = Trend.weeklySlope(index.body.filter { $0.date >= month }.map { ($0.date, $0.ema) })
        }
    }

    private var active: BodyPoint? {
        guard let picked else { return nil }
        return points.min { abs($0.date.timeIntervalSince(picked)) < abs($1.date.timeIntervalSince(picked)) }
    }

    @ViewBuilder
    private func chart(_ unit: WeightUnit) -> some View {
        if points.isEmpty {
            Text("За этот период замеров нет.").font(.subheadline).foregroundStyle(Theme.textSecondary).frame(maxWidth: .infinity, minHeight: 100)
        } else {
            Chart {
                ForEach(points) { p in
                    PointMark(x: .value("Дата", p.date), y: .value("Вес", unit.fromKg(p.weight))).symbolSize(16).foregroundStyle(Theme.textTertiary.opacity(0.75))
                }
                ForEach(points) { p in
                    LineMark(x: .value("Дата", p.date), y: .value("Тренд", unit.fromKg(p.ema)))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .foregroundStyle(accent)
                }
                if let target = settings.data.targetWeight {
                    RuleMark(y: .value("Цель", unit.fromKg(target))).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(Theme.series[1])
                }
                if let active {
                    RuleMark(x: .value("Дата", active.date)).lineStyle(StrokeStyle(lineWidth: 1)).foregroundStyle(Theme.textSecondary)
                }
            }
            .chartYScale(domain: domain(unit))
            .chartXSelection(value: $picked)
            .duneAxes()
            .frame(height: 220)
        }
    }

    private func domain(_ unit: WeightUnit) -> ClosedRange<Double> {
        var values = points.flatMap { [$0.weight, $0.ema] }
        if let t = settings.data.targetWeight { values.append(t) }
        let lo = unit.fromKg(values.min() ?? 0), hi = unit.fromKg(values.max() ?? 1)
        let pad = max(0.5, (hi - lo) * 0.1)
        return (lo - pad)...(hi + pad)
    }
}

private struct RecentWeights: View {
    @Environment(TrainingIndex.self) private var index
    @Environment(SessionController.self) private var session
    @Environment(AppSettings.self) private var settings
    @State private var expanded = false

    var body: some View {
        let list = Array(index.body.suffix(expanded ? 60 : 5).reversed())
        VStack(alignment: .leading, spacing: 0) {
            CardHeader(title: "Записи") {
                if index.body.count > 5 { Button(expanded ? "Свернуть" : "Больше") { withAnimation(.snappy) { expanded.toggle() } }.font(.subheadline.weight(.medium)) }
            }
            .padding(.bottom, 6)
            ForEach(list) { p in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Fmt.dayYear(p.date)).font(.subheadline).foregroundStyle(Theme.textPrimary)
                        if !p.note.isEmpty { Text(p.note).font(.caption).foregroundStyle(Theme.textSecondary) }
                    }
                    Spacer()
                    Text(Fmt.weight1(p.weight, settings.unit)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                    Menu {
                        Button(role: .destructive) { Task { await session.deleteBody(p.id) } } label: { Label("Удалить запись", systemImage: "trash") }
                    } label: { MenuDots() }.duneMenu()
                }
                .frame(minHeight: 44)
                if p.id != list.last?.id { Hairline() }
            }
        }
        .duneCard()
    }
}

struct BodyWeightSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var value = 0.0
    @State private var date = Date.now
    @State private var note = ""

    var body: some View {
        let unit = settings.unit
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 18) {
                    RoundIconButton(symbol: "minus", label: "Меньше на 0,1", size: 46) { value = max(0, ((value - 0.1) * 10).rounded() / 10) }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        DecimalField(placeholder: "0", value: $value, fraction: 1)
                            .font(.serif(size: 46, weight: .bold)).multilineTextAlignment(.center).fixedSize()
                        Text(unit.title).font(.title3).foregroundStyle(Theme.textSecondary)
                    }
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    RoundIconButton(symbol: "plus", label: "Больше на 0,1", size: 46) { value = ((value + 0.1) * 10).rounded() / 10 }
                }
                .duneCard()
                VStack(spacing: 12) {
                    DatePicker("Когда", selection: $date, in: ...Date.now).datePickerStyle(.compact)
                    Hairline()
                    TextField("Заметка, если нужна", text: $note)
                }
                .duneCard()
                Spacer(minLength: 0)
                Button("Сохранить") {
                    let kg = unit.toKg(value)
                    dismiss()
                    Task { await session.addBody(weight: kg, date: date, note: note) }
                }
                .buttonStyle(DunePrimaryButton())
                .disabled(value <= 0)
            }
            .padding(Theme.gutter)
            .duneScreen()
            .navigationTitle("Вес тела")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        }
        .onAppear { if value == 0, let last = index.body.last { value = (unit.fromKg(last.weight) * 10).rounded() / 10 } }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Обхваты

private struct MeasuresCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SessionController.self) private var session
    @Query(sort: \MeasureEntry.date) private var entries: [MeasureEntry]
    @State private var adding = false

    var body: some View {
        let kinds = MeasureKind.allCases.filter(settings.data.measures.contains)
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Обхваты", symbol: "ruler") {
                NavigationLink { MeasureKindsView() } label: {
                    Image(systemName: "slider.horizontal.3").font(.body.weight(.medium)).foregroundStyle(Theme.textSecondary).frame(width: 34, height: 34)
                }
                .accessibilityLabel("Выбрать обхваты")
                if !kinds.isEmpty { RoundIconButton(symbol: "plus", label: "Добавить обхваты", size: 34, filled: true) { adding = true } }
            }
            if kinds.isEmpty {
                Text("Обхваты выключены. Нужные можно включить кнопкой выше.").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            ForEach(kinds) { kind in
                let list = entries.filter { $0.kindRaw == kind.rawValue }
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kind.title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
                        Text(list.last.map { Fmt.relativeDay($0.date) } ?? "нет замеров").font(.caption).foregroundStyle(Theme.textSecondary)
                    }
                    .frame(width: 96, alignment: .leading)
                    if list.count > 1 { Sparkline(values: list.suffix(20).map(\.value), color: kind.color).frame(height: 34) } else { Spacer() }
                    if let last = list.last {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(Fmt.num(last.value, 1)) \(kind.unit)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                            if list.count > 1 { Text(Fmt.signed(last.value - list[0].value)).font(.caption).foregroundStyle(Theme.textSecondary) }
                        }
                        .monospacedDigit()
                        .fixedSize()
                    }
                }
                .frame(minHeight: 44)
                .contextMenu {
                    if let last = list.last {
                        Button(role: .destructive) { session.context.delete(last); session.save() } label: { Label("Удалить последний замер", systemImage: "trash") }
                    }
                }
            }
        }
        .duneCard()
        .duneSheet(isPresented: $adding) { MeasureSheet(kinds: kinds) }
    }
}

private struct MeasureSheet: View {
    let kinds: [MeasureKind]
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @State private var date = Date.now
    @State private var values: [MeasureKind: Double] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section { DatePicker("Дата", selection: $date, in: ...Date.now, displayedComponents: .date) }.listRowBackground(Theme.bgSurface)
                Section {
                    ForEach(kinds) { k in
                        HStack {
                            Text(k.title)
                            DecimalField(placeholder: "не менять", value: Binding(get: { values[k] ?? 0 }, set: { values[k] = $0 }), fraction: 1).multilineTextAlignment(.trailing)
                            Text(k.unit).foregroundStyle(Theme.textSecondary)
                        }
                    }
                } footer: { Text("Пустые поля не сохраняются.") }
                .listRowBackground(Theme.bgSurface)
            }
            .duneForm()
            .navigationTitle("Обхваты")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        for (k, v) in values where v > 0 { session.context.insert(MeasureEntry(date: date, kind: k, value: v)) }
                        session.save()
                        dismiss()
                    }
                    .disabled(!values.values.contains { $0 > 0 })
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct MeasureKindsView: View {
    @Environment(AppSettings.self) private var settings
    var body: some View {
        List {
            Section {
                ForEach(MeasureKind.allCases) { k in
                    Toggle(k.title + (k == .bodyFat ? ", %" : ""), isOn: Binding(
                        get: { settings.data.measures.contains(k) },
                        set: { on in if on { settings.data.measures.append(k) } else { settings.data.measures.removeAll { $0 == k } } }
                    ))
                }
                .listRowBackground(Theme.bgSurface)
            } footer: { Text("Выключенные обхваты не показываются, но их история сохраняется.") }
        }
        .duneForm()
        .navigationTitle("Обхваты")
        .navigationBarTitleDisplayMode(.inline)
    }
}
