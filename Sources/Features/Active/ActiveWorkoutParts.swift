import SwiftUI
import SwiftData

struct WorkoutHeaderRow: View {
    @Bindable var workout: Workout
    let mode: WorkoutMode
    @Environment(SessionController.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Название", text: $workout.name)
                .font(.serif(.title2, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .submitLabel(.done)
            if mode == .edit {
                DatePicker("Начало", selection: $workout.startedAt, in: ...Date.now).datePickerStyle(.compact)
                    .onChange(of: workout.startedAt) { old, new in
                        // Длительность сохраняется при переносе даты.
                        if let end = workout.endedAt { workout.endedAt = end.addingTimeInterval(new.timeIntervalSince(old)) }
                    }
                StepperRow(title: "Длительность", value: "\(minutes) мин",
                           onMinus: { setMinutes(minutes - 5) }, onPlus: { setMinutes(minutes + 5) })
            }
            TextField("Заметка", text: $workout.notes, prompt: Text("Заметка к тренировке").foregroundStyle(Theme.textTertiary), axis: .vertical)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1...4)
        }
        .padding(.horizontal, Theme.gutter + 4)
        .padding(.top, 12)
        .padding(.bottom, 14)
    }

    private var minutes: Int { Int(((workout.endedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt) / 60).rounded()) }
    private func setMinutes(_ m: Int) { workout.endedAt = workout.startedAt.addingTimeInterval(Double(max(5, m)) * 60) }
}

/// Верхняя строка: часы, тоннаж и подходы живут в отдельных subview.
struct LiveStatsBar: View {
    let workout: Workout
    var body: some View {
        HStack(spacing: 0) {
            cell("Время") { SessionClock(start: workout.startedAt) }
            cell("Тоннаж") { LiveTonnage(workout: workout) }
            cell("Подходы") { LiveSets(workout: workout) }
        }
        .padding(.vertical, 8)
        .background(Theme.bgPrimary)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func cell<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(spacing: 1) {
            content().font(.headline).monospacedDigit().foregroundStyle(Theme.textPrimary).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption2).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct LiveTonnage: View {
    let workout: Workout
    @Environment(AppSettings.self) private var settings
    var body: some View {
        Text(Fmt.tonnage(workout.tonnage, settings.unit))
            .contentTransition(.numericText())
            .animation(.snappy, value: workout.tonnage)
    }
}

private struct LiveSets: View {
    let workout: Workout
    var body: some View { Text("\(workout.completedSets) / \(workout.totalSets)") }
}

// MARK: - Отдых

struct RestBar: View {
    @Environment(SessionController.self) private var session
    var body: some View {
        Group {
            if session.rest.isRunning {
                HStack(spacing: 10) {
                    button("−15", "Минус 15 секунд") { session.rest.adjust(-15) }
                    RestProgress(timer: session.rest)
                    button("+15", "Плюс 15 секунд") { session.rest.adjust(15) }
                    Button { session.rest.stop() } label: {
                        Image(systemName: "forward.end").font(.body.weight(.medium)).foregroundStyle(Theme.textPrimary).frame(width: 44, height: 44)
                    }
                    .buttonStyle(DuneRowButton())
                    .accessibilityLabel("Пропустить отдых")
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 8)
                .background(Theme.bgSurface)
                .overlay(alignment: .top) { Hairline() }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.28), value: session.rest.isRunning)
    }

    private func button(_ title: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                .frame(width: 52, height: 40)
                .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(DuneRowButton())
        .accessibilityLabel(label)
    }
}

private struct RestProgress: View {
    let timer: RestTimer
    @Environment(\.duneAccent) private var accent
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { t in
            let left = timer.remaining(at: t.date)
            VStack(spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Fmt.clock(left)).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                    if !timer.title.isEmpty { Text(timer.title).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1) }
                }
                ProgressBar(value: Double(left) / Double(max(1, timer.total)), color: accent, height: 5)
                    .animation(.linear(duration: 1), value: left)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Отдых")
    }
}

// MARK: - Панель над клавиатурой

struct KeyboardBar: View {
    let field: SetField
    let onStep: (Double) -> Void
    let onNext: () -> Void
    let onDone: () -> Void
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(spacing: 6) {
            ForEach(steps, id: \.self) { s in
                Button { onStep(s) } label: {
                    Text(Fmt.signed(s, 2)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(DuneRowButton())
            }
            Button("Далее", action: onNext).buttonStyle(DuneSecondaryButton(compact: true)).fixedSize()
            Button("Готово", action: onDone).buttonStyle(DunePrimaryButton(compact: true)).fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.bgSurface)
        .overlay(alignment: .top) { Hairline() }
    }

    private var steps: [Double] {
        if case .reps = field { return [-1, 1] }
        let a = settings.data.stepSmall, b = settings.data.stepBig
        return [-b, -a, a, b]
    }
}

// MARK: - Рекорд

struct PRToast: View {
    @Environment(SessionController.self) private var session
    @Environment(AppSettings.self) private var settings
    @Environment(\.duneAccent) private var accent

    var body: some View {
        ZStack {
            if let pr = session.livePR {
                HStack(spacing: 12) {
                    Image(systemName: "trophy.fill").font(.title3).foregroundStyle(Theme.onAccent)
                        .frame(width: 42, height: 42).background(accent, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Рекорд: " + pr.kinds.map(\.inline).joined(separator: ", "))
                            .font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1)
                        Text(value(pr)).font(.serif(.headline)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                        Text(pr.exerciseName).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(Theme.bgSurface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(accent, lineWidth: 1.5))
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 60)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture { session.livePR = nil }
                .accessibilityElement(children: .combine)
            }
        }
        .animation(.spring(duration: 0.45, bounce: 0.25), value: session.livePR)
        .task(id: session.livePR?.id) {
            guard session.livePR != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { session.livePR = nil }
        }
    }

    private func value(_ pr: LivePR) -> String {
        guard pr.weight > 0 else { return Fmt.count(pr.reps, "повтор", "повтора", "повторов") }
        return "\(Fmt.weightU(pr.weight, settings.unit)) × \(pr.reps), 1ПМ \(Fmt.weight1(pr.oneRM, settings.unit))"
    }
}

// MARK: - Листы

struct ReorderSheet: View {
    let workout: Workout
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @State private var list: [WorkoutExercise] = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(list, id: \.uid) { e in
                    HStack {
                        Text(e.nameSnapshot).foregroundStyle(Theme.textPrimary)
                        Spacer()
                        if e.supersetGroup > 0 { SupersetTag(group: e.supersetGroup) }
                    }
                    .listRowBackground(Theme.bgSurface)
                }
                .onMove { list.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .duneForm()
            .navigationTitle("Порядок упражнений")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Готово") { session.reorder(list, in: workout); dismiss() } }
            }
        }
        .onAppear { list = workout.orderedExercises }
        .presentationDetents([.medium, .large])
    }
}

struct NoteSheet: View {
    @Bindable var item: WorkoutExercise
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @FocusState private var focused: Bool
    var body: some View {
        NavigationStack {
            TextField("Ощущения, техника, настройки", text: $item.note, axis: .vertical)
                .lineLimit(4...10)
                .focused($focused)
                .duneCard()
                .padding(Theme.gutter)
                .frame(maxHeight: .infinity, alignment: .top)
                .duneScreen()
                .navigationTitle(item.nameSnapshot)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { session.save(); dismiss() } } }
        }
        .onAppear { focused = true }
        .presentationDetents([.medium])
    }
}

struct PlateCalculatorSheet: View {
    let startKg: Double
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var total: Double = 0

    var body: some View {
        let unit = settings.unit
        let result = PlateMath.solve(total: total, bar: settings.data.barWeight, plates: settings.data.plates)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            DecimalField(placeholder: "0", value: $total)
                                .font(.serif(size: 46, weight: .bold))
                                .multilineTextAlignment(.trailing)
                                .fixedSize()
                            Text(unit.title).font(.title3).foregroundStyle(Theme.textSecondary)
                        }
                        .foregroundStyle(Theme.textPrimary)
                        HStack(spacing: 8) {
                            ForEach([-settings.data.stepBig, -settings.data.stepSmall, settings.data.stepSmall, settings.data.stepBig], id: \.self) { s in
                                Button(Fmt.signed(s, 2)) { total = max(0, total + s) }
                                    .buttonStyle(DuneSecondaryButton(compact: true))
                                    .monospacedDigit()
                            }
                        }
                        BarbellVisualView(plates: result.perSide, unit: unit)
                    }
                    .frame(maxWidth: .infinity)
                    .duneCard()
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeader(title: "На каждую сторону")
                        if result.perSide.isEmpty {
                            Text(total > 0 && total < settings.data.barWeight ? "Меньше веса грифа" : "Только гриф \(Fmt.num(settings.data.barWeight, 2)) \(unit.title)")
                                .foregroundStyle(Theme.textSecondary)
                        }
                        ForEach(grouped(result.perSide), id: \.0) { plate, count in
                            HStack(spacing: 12) {
                                Circle().fill(BarbellVisualView.color(plate, unit: unit)).frame(width: 18, height: 18)
                                    .overlay(Circle().strokeBorder(Theme.borderSubtle, lineWidth: 1))
                                Text("\(Fmt.num(plate, 2)) \(unit.title)").foregroundStyle(Theme.textPrimary)
                                Spacer()
                                Text("× \(count)").font(.body.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                            }
                            .monospacedDigit()
                        }
                        if result.leftover > 0.01 {
                            Label("Не хватает \(Fmt.num(result.leftover, 2)) \(unit.title): таких блинов нет в настройках", systemImage: "exclamationmark.circle")
                                .font(.footnote).foregroundStyle(Theme.danger)
                        }
                    }
                    .duneCard()
                    Text("Гриф \(Fmt.num(settings.data.barWeight, 2)) \(unit.title). Гриф и набор блинов меняются в настройках.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                .padding(Theme.gutter)
            }
            .scrollDismissesKeyboard(.immediately)
            .duneScreen()
            .navigationTitle("Калькулятор блинов")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .onAppear { total = max(settings.data.barWeight, (unit.fromKg(startKg) * 100).rounded() / 100) }
        .presentationDetents([.large])
    }

    private func grouped(_ plates: [Double]) -> [(Double, Int)] {
        var out: [(Double, Int)] = []
        for p in plates {
            if let last = out.last, last.0 == p { out[out.count - 1].1 += 1 } else { out.append((p, 1)) }
        }
        return out
    }
}
