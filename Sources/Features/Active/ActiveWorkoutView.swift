import SwiftUI
import SwiftData
import UIKit

enum WorkoutMode { case live, edit }

enum SetField: Hashable {
    case weight(UUID), reps(UUID)
    var setID: UUID {
        switch self { case .weight(let id), .reps(let id): return id }
    }
}

private enum ActiveSheet: Identifiable {
    case add, reorder
    case replace(WorkoutExercise)
    case note(WorkoutExercise)
    case history(UUID, String)
    case plates(Double)
    var id: String {
        switch self {
        case .add: return "add"
        case .reorder: return "reorder"
        case .replace(let e): return "replace" + e.uid.uuidString
        case .note(let e): return "note" + e.uid.uuidString
        case .history(let id, _): return "history" + id.uuidString
        case .plates(let w): return "plates\(w)"
        }
    }
}

/// Экран тренировки. В режиме edit тот же экран правит запись из истории.
struct ActiveWorkoutView: View {
    let workout: Workout
    let mode: WorkoutMode
    var onDone: () -> Void = {}

    @Environment(SessionController.self) private var session
    @Environment(AppSettings.self) private var settings
    @FocusState private var focus: SetField?
    @State private var sheet: ActiveSheet?
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var finishing = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if mode == .live { LiveStatsBar(workout: workout) }
                List {
                    WorkoutHeaderRow(workout: workout, mode: mode)
                        .plainRow()
                    ForEach(workout.orderedExercises, id: \.uid) { e in
                        ExerciseBlock(workout: workout, item: e, mode: mode, focus: $focus, onSheet: { sheet = $0 })
                    }
                    footer.plainRow()
                }
                .listStyle(.plain)
                .environment(\.defaultMinListRowHeight, 1)
                .scrollDismissesKeyboard(.interactively)
                .duneForm()
            }
            .duneScreen()
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
            .overlay(alignment: .top) { if mode == .live { PRToast() } }
            .navigationTitle(mode == .live ? "Тренировка" : "Правка тренировки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .duneSheet(item: $sheet, content: sheetView)
        .confirmationDialog("Завершить тренировку?", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Завершить") { finish() }
            Button("Продолжить тренировку", role: .cancel) {}
        } message: { Text(finishMessage) }
        .confirmationDialog("Удалить текущую тренировку?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Удалить без сохранения", role: .destructive) { focus = nil; session.discard() }
            Button("Отмена", role: .cancel) {}
        } message: { Text("Все подходы этой тренировки пропадут.") }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.setTick)
        .sensoryFeedback(.success, trigger: session.prTick)
        .sensoryFeedback(.success, trigger: session.rest.finishedTick)
        .onAppear { if mode == .live { UIApplication.shared.isIdleTimerDisabled = settings.data.keepAwake } }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if mode == .live {
            ToolbarItem(placement: .topBarLeading) {
                Button { focus = nil; session.isPresented = false } label: { Image(systemName: "chevron.down") }
                    .accessibilityLabel("Свернуть")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Завершить") {
                    focus = nil
                    if workout.completedSets == 0 { confirmDiscard = true }
                    else if workout.completedSets < workout.totalSets { confirmFinish = true }
                    else { finish() }
                }
                .fontWeight(.semibold)
                .disabled(finishing)
            }
        } else {
            ToolbarItem(placement: .confirmationAction) { Button("Готово") { focus = nil; onDone() } }
        }
    }

    private var finishMessage: String {
        let open = workout.totalSets - workout.completedSets
        return "\(Fmt.count(open, "подход не отмечен", "подхода не отмечены", "подходов не отмечены")) и не попадут в историю."
    }

    private func finish() {
        guard !finishing else { return }
        finishing = true
        Task { await session.finish() }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button { sheet = .add } label: { Label("Добавить упражнение", systemImage: "plus") }
                .buttonStyle(DuneSecondaryButton())
            HStack(spacing: 10) {
                if workout.exercises.count > 1 {
                    Button { sheet = .reorder } label: { Label("Порядок", systemImage: "arrow.up.arrow.down") }
                        .buttonStyle(DuneSecondaryButton())
                }
                if mode == .live {
                    Button { confirmDiscard = true } label: { Text("Удалить") }
                        .buttonStyle(DuneSecondaryButton(tint: Theme.danger))
                }
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 30)
    }

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: 0) {
            if mode == .live { RestBar() }
            if let focus { KeyboardBar(field: focus, onStep: step, onNext: next, onDone: { self.focus = nil }) }
        }
    }

    // MARK: Клавиатура

    private func find(_ id: UUID) -> SetEntry? {
        for e in workout.exercises { if let s = e.sets.first(where: { $0.uid == id }) { return s } }
        return nil
    }

    private func step(_ delta: Double) {
        guard let focus, let s = find(focus.setID) else { return }
        switch focus {
        case .weight:
            let v = max(0, settings.unit.fromKg(s.weight) + delta)
            s.weight = settings.unit.toKg((v * 100).rounded() / 100)
        case .reps:
            s.reps = max(0, s.reps + Int(delta))
        }
    }

    private func next() {
        guard let current = focus else { return }
        var fields: [SetField] = []
        for e in workout.orderedExercises {
            let timed = session.exercise(e.exerciseID)?.tracking == .timed
            for s in e.orderedSets where !s.isCompleted || s.uid == current.setID {
                if !timed { fields.append(.weight(s.uid)) }
                fields.append(.reps(s.uid))
            }
        }
        guard let i = fields.firstIndex(of: current), i + 1 < fields.count else { focus = nil; return }
        focus = fields[i + 1]
    }

    // MARK: Листы

    @ViewBuilder
    private func sheetView(_ s: ActiveSheet) -> some View {
        switch s {
        case .add: ExercisePickerSheet(multiple: true) { session.add($0, to: workout) }
        case .replace(let e): ExercisePickerSheet(multiple: false) { if let x = $0.first { session.replace(e, with: x, in: workout) } }
        case .reorder: ReorderSheet(workout: workout)
        case .note(let e): NoteSheet(item: e)
        case .history(let id, let name): ExerciseHistorySheet(id: id, name: name)
        case .plates(let kg): PlateCalculatorSheet(startKg: kg)
        }
    }

    // MARK: Блок упражнения

    /// Заголовок, подходы и подвал — отдельные строки List: так работает свайп, а правка подхода не трогает соседей.
    private struct ExerciseBlock: View {
        let workout: Workout
        let item: WorkoutExercise
        let mode: WorkoutMode
        var focus: FocusState<SetField?>.Binding
        let onSheet: (ActiveSheet) -> Void
        @Environment(SessionController.self) private var session
        @Environment(TrainingIndex.self) private var index

        var body: some View {
            let exercise = session.exercise(item.exerciseID)
            let tracking = exercise?.tracking ?? .weighted
            let last = index.lastRecord(for: item.exerciseID, excluding: workout.uid, before: workout.startedAt)
            let sets = item.orderedSets
            ExerciseHeaderRow(workout: workout, item: item, exercise: exercise, last: last, onSheet: onSheet)
                .cardRow(.top)
            ForEach(sets, id: \.uid) { s in
                SetRow(entry: s, ordinal: ordinal(s, in: sets), hint: hint(s, in: sets, last: last), tracking: tracking, focus: focus) {
                    session.toggle(s, of: item, in: workout, live: mode == .live)
                }
                .cardRow(.middle)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) { session.delete(s, from: item) } label: { Label("Удалить", systemImage: "trash") }
                }
            }
            HStack(spacing: 8) {
                Button { session.addSet(to: item) } label: { Label("Подход", systemImage: "plus") }
                    .buttonStyle(DuneSecondaryButton(compact: true))
                if tracking == .weighted {
                    Button { session.generateWarmup(item) } label: { Label("Разминка", systemImage: "thermometer.low") }
                        .buttonStyle(DuneSecondaryButton(compact: true))
                        .disabled(!item.sets.contains { $0.kind.isWorking && $0.weight > 0 })
                }
                Spacer(minLength: 0)
                if exercise?.equipment == .barbell {
                    RoundIconButton(symbol: "circle.circle", label: "Калькулятор блинов") {
                        onSheet(.plates(sets.first { !$0.isCompleted }?.weight ?? sets.last?.weight ?? 0))
                    }
                }
            }
            .padding(.top, 8)
            .cardRow(.bottom)
        }

        private func ordinal(_ s: SetEntry, in list: [SetEntry]) -> Int {
            list.filter { $0.kind.isWorking && $0.order <= s.order }.count
        }

        private func hint(_ s: SetEntry, in list: [SetEntry], last: ExercisePoint?) -> SetRecord? {
            guard s.kind.isWorking, let ref = last?.record.working else { return nil }
            let i = ordinal(s, in: list) - 1
            return ref.indices.contains(i) ? ref[i] : ref.last
        }
    }

    private struct ExerciseHeaderRow: View {
        let workout: Workout
        let item: WorkoutExercise
        let exercise: Exercise?
        let last: ExercisePoint?
        let onSheet: (ActiveSheet) -> Void
        @Environment(SessionController.self) private var session
        @Environment(AppSettings.self) private var settings
        @Environment(\.duneAccent) private var accent

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        if item.supersetGroup > 0 { SupersetTag(group: item.supersetGroup) }
                        Text(exercise?.name ?? item.nameSnapshot).font(.serif(.headline)).foregroundStyle(Theme.textPrimary)
                    }
                    Spacer(minLength: 4)
                    menu
                }
                if let last {
                    HStack(spacing: 10) {
                        Button { onSheet(.history(item.exerciseID, item.nameSnapshot)) } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Прошлый раз, \(Fmt.relativeDay(last.date))").font(.caption).foregroundStyle(Theme.textSecondary)
                                Text(last.record.summary(settings.unit)).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(Theme.textPrimary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(DuneRowButton())
                        .accessibilityHint("Открыть историю и график")
                        Button { session.fillFromLast(item, in: workout) } label: {
                            Text("Заполнить").font(.footnote.weight(.semibold)).foregroundStyle(accent)
                                .padding(.horizontal, 12).frame(height: 32)
                                .background(accent.opacity(0.13), in: Capsule())
                        }
                        .buttonStyle(DuneRowButton())
                        .accessibilityLabel("Заполнить как прошлый раз")
                    }
                }
                if !item.note.isEmpty {
                    Button { onSheet(.note(item)) } label: {
                        Label(item.note, systemImage: "note.text").font(.footnote).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.leading)
                    }
                    .buttonStyle(DuneRowButton())
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 6)
        }

        private var menu: some View {
            let list = workout.orderedExercises
            let i = list.firstIndex { $0.uid == item.uid } ?? 0
            return Menu {
                Button { onSheet(.history(item.exerciseID, item.nameSnapshot)) } label: { Label("История и график", systemImage: "chart.xyaxis.line") }
                Button { onSheet(.note(item)) } label: { Label(item.note.isEmpty ? "Добавить заметку" : "Изменить заметку", systemImage: "note.text") }
                Picker(selection: Binding(get: { item.restSeconds }, set: { item.restSeconds = $0; session.save() })) {
                    ForEach([0, 30, 45, 60, 75, 90, 120, 150, 180, 210, 240, 300], id: \.self) { Text($0 == 0 ? "Без таймера" : Fmt.clock($0)).tag($0) }
                } label: { Label("Отдых: \(Fmt.clock(item.restSeconds))", systemImage: "timer") }
                .pickerStyle(.menu)
                Divider()
                if i + 1 < list.count && (item.supersetGroup == 0 || list[i + 1].supersetGroup != item.supersetGroup) {
                    Button { session.linkWithNext(item, in: workout) } label: { Label("Суперсет со следующим", systemImage: "link") }
                }
                if item.supersetGroup != 0 {
                    Button { session.unlink(item, in: workout) } label: { Label("Убрать из суперсета", systemImage: "link.badge.plus") }
                }
                if i > 0 { Button { session.move(item, by: -1, in: workout) } label: { Label("Выше", systemImage: "arrow.up") } }
                if i + 1 < list.count { Button { session.move(item, by: 1, in: workout) } label: { Label("Ниже", systemImage: "arrow.down") } }
                Button { onSheet(.replace(item)) } label: { Label("Заменить", systemImage: "arrow.triangle.2.circlepath") }
                Divider()
                Button(role: .destructive) { session.remove(item, from: workout) } label: { Label("Удалить упражнение", systemImage: "trash") }
            } label: { MenuDots() }.duneMenu()
        }
    }
}

// MARK: - Строка подхода

struct SetRow: View {
    @Bindable var entry: SetEntry
    let ordinal: Int
    let hint: SetRecord?
    let tracking: Tracking
    var focus: FocusState<SetField?>.Binding
    let onToggle: () -> Void
    @Environment(AppSettings.self) private var settings
    @Environment(SessionController.self) private var session
    @Environment(TrainingIndex.self) private var index
    @Environment(\.duneAccent) private var accent

    var body: some View {
        let unit = settings.unit
        HStack(spacing: 8) {
            kindMenu
            if tracking != .timed {
                box(unit.title, focused: focus.wrappedValue == .weight(entry.uid)) {
                    DecimalField(placeholder: hint.map { Fmt.weight($0.weight, unit) } ?? "0",
                                 value: Binding(get: { unit.fromKg(entry.weight) }, set: { entry.weight = unit.toKg($0) }))
                        .focused(focus, equals: .weight(entry.uid))
                }
                .accessibilityLabel("Вес")
            }
            box(tracking.repsTitle, focused: focus.wrappedValue == .reps(entry.uid)) {
                DecimalField(placeholder: hint.map { "\($0.reps)" } ?? "0",
                             value: Binding(get: { Double(entry.reps) }, set: { entry.reps = Int(min($0, 9999)) }), fraction: 0)
                    .focused(focus, equals: .reps(entry.uid))
            }
            .accessibilityLabel(tracking == .timed ? "Секунды" : "Повторы")
            if settings.data.effort != .off && entry.kind.isWorking { effortMenu }
            check
        }
        .padding(.vertical, 4)
    }

    private func box<C: View>(_ unit: String, focused: Bool, @ViewBuilder content: () -> C) -> some View {
        HStack(spacing: 4) {
            content().font(.body.weight(.semibold)).foregroundStyle(Theme.textPrimary).multilineTextAlignment(.trailing)
            Text(unit).font(.caption).foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 42)
        .background(entry.isCompleted ? accent.opacity(0.13) : Theme.bgPrimary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(focused ? accent : Theme.borderSubtle, lineWidth: focused ? 1.5 : 1))
    }

    private var kindMenu: some View {
        Menu {
            Picker("Тип подхода", selection: Binding(get: { entry.kind }, set: { entry.kind = $0; session.save() })) {
                ForEach(SetKind.allCases) { Text($0.letter.isEmpty ? $0.title : "\($0.title) (\($0.letter))").tag($0) }
            }
        } label: {
            Text(entry.kind == .normal ? "\(ordinal)" : entry.kind.letter)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(entry.kind.color)
                .frame(width: 34, height: 42)
                .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isRecord {
                        Image(systemName: "trophy.fill").font(.system(size: 9)).foregroundStyle(Theme.onAccent)
                            .frame(width: 17, height: 17).background(accent, in: Circle()).offset(x: 5, y: -5)
                    }
                }
        }
        .duneMenu()
        .accessibilityLabel("Подход \(ordinal), \(entry.kind.title)" + (isRecord ? ", рекорд" : ""))
    }

    private var isRecord: Bool {
        entry.isCompleted && (session.livePRSets.contains(entry.uid) || index.snapshot.setPRs[entry.uid] != nil)
    }

    private var effortMenu: some View {
        let mode = settings.data.effort
        return Menu {
            Picker(mode.title, selection: Binding(get: { entry.rpe }, set: { entry.rpe = $0; session.save() })) {
                Text("Нет").tag(Double?.none)
                ForEach(mode.options, id: \.self) { Text(mode.label($0)).tag(Double?.some($0)) }
            }
        } label: {
            VStack(spacing: 0) {
                Text(entry.rpe.map(mode.label) ?? "–").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                Text(mode.title).font(.system(size: 9, weight: .medium)).foregroundStyle(Theme.textTertiary)
            }
            .frame(width: 38, height: 42)
            .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .duneMenu()
        .accessibilityLabel(mode.title)
    }

    private var check: some View {
        Button {
            if !entry.isCompleted && entry.reps == 0 {
                // Пустые повторы берём из прошлого раза, иначе просим ввести.
                guard let hint, hint.reps > 0 else { focus.wrappedValue = .reps(entry.uid); return }
                entry.reps = hint.reps
                if entry.weight == 0 { entry.weight = hint.weight }
            }
            onToggle()
        } label: {
            Image(systemName: "checkmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(entry.isCompleted ? Theme.onAccent : Theme.textTertiary)
                .frame(width: 44, height: 42)
                .background(entry.isCompleted ? accent : Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .animation(.snappy(duration: 0.2), value: entry.isCompleted)
        }
        .buttonStyle(DuneRowButton())
        .accessibilityLabel(entry.isCompleted ? "Подход выполнен" : "Отметить подход")
        .accessibilityAddTraits(entry.isCompleted ? .isSelected : [])
    }
}

// MARK: - Карточка из строк List

enum CardPosition { case top, middle, bottom }

private struct CardSegment: View {
    let position: CardPosition
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
            .fill(Theme.bgSurface)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.borderSubtle, lineWidth: 1))
            .padding(.top, position == .top ? 0 : -44)
            .padding(.bottom, position == .bottom ? 0 : -44)
            .clipped()
    }
}

extension View {
    fileprivate func plainRow() -> some View {
        listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Theme.bgPrimary)
    }

    fileprivate func cardRow(_ position: CardPosition) -> some View {
        self
            .padding(.horizontal, 12)
            .padding(.bottom, position == .bottom ? 14 : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardSegment(position: position))
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, position == .bottom ? 14 : 0)
            .buttonStyle(.borderless)
            .plainRow()
    }
}
