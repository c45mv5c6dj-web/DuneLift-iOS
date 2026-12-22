import Foundation
import Observation
import SwiftData

struct LivePR: Equatable, Identifiable {
    var id = UUID()
    var exerciseName: String
    var kinds: [PRKind]
    var weight: Double
    var reps: Int
    var oneRM: Double
}

struct SessionSummary: Identifiable {
    var id: UUID { record.id }
    var record: SessionRecord
    var previous: SessionRecord?
    var prs: [PRRecord]
}

/// Активная тренировка: все правки проходят здесь и сразу сохраняются.
@Observable
@MainActor
final class SessionController {
    let container: ModelContainer
    let context: ModelContext
    let settings: AppSettings
    let index: TrainingIndex
    let rest = RestTimer()

    private(set) var active: Workout?
    var isPresented = false
    var summary: SessionSummary?
    var livePR: LivePR?
    /// Подходы текущей тренировки, побившие рекорд.
    private(set) var livePRSets: Set<UUID> = []
    private(set) var prTick = 0
    private(set) var setTick = 0
    /// Экран закрывается: капсулу показывать не нужно.
    private(set) var isClosing = false

    init(container: ModelContainer, settings: AppSettings, index: TrainingIndex) {
        self.container = container
        self.context = container.mainContext
        self.settings = settings
        self.index = index
    }

    var showsCapsule: Bool { active != nil && !isPresented && !isClosing }

    func restore() {
        let all = (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)]))) ?? []
        active = all.first { $0.endedAt == nil }
    }

    func save() {
        if context.hasChanges { try? context.save() }
    }

    func reindex() async {
        save()
        await index.rebuild(container: container, formula: settings.data.formula)
    }

    func exercise(_ id: UUID) -> Exercise? {
        var d = FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.name)])
        d.includePendingChanges = true
        return library(d)[id]
    }

    @ObservationIgnored private var cache: [UUID: Exercise] = [:]
    private func library(_ d: FetchDescriptor<Exercise>) -> [UUID: Exercise] {
        if cache.isEmpty {
            let all = (try? context.fetch(d)) ?? []
            cache = Dictionary(all.map { ($0.uid, $0) }, uniquingKeysWith: { a, _ in a })
        }
        return cache
    }
    func invalidateLibrary() { cache = [:] }

    /// Удаляет модели, когда экран уже убрал их строки: чтение удалённой модели из анимации списка завершает приложение.
    private func retire(_ models: [any PersistentModel]) {
        guard !models.isEmpty else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            for m in models where !m.isDeleted && m.modelContext != nil { context.delete(m) }
            save()
        }
    }

    /// Удаление записи из списка на @Query: список обновляется сразу, на диск изменение уходит после анимации.
    func delete(_ model: any PersistentModel) {
        context.delete(model)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            save()
        }
    }

    /// Подходы и упражнения без родителя остаются, только если приложение закрыли между отвязкой и удалением.
    func purgeOrphans() {
        let container = container
        Task.detached(priority: .background) {
            let c = ModelContext(container)
            for s in (try? c.fetch(FetchDescriptor<SetEntry>())) ?? [] where s.exercise == nil { c.delete(s) }
            for e in (try? c.fetch(FetchDescriptor<WorkoutExercise>())) ?? [] where e.workout == nil { c.delete(e) }
            for i in (try? c.fetch(FetchDescriptor<TemplateItem>())) ?? [] where i.day == nil { c.delete(i) }
            if c.hasChanges { try? c.save() }
        }
    }

    // MARK: Массовые операции
    // Выполняются в главном контексте: @Query на открытых экранах не переживает удаление из чужого контекста.

    func loadDemo() async { await bulk { DemoData.install($0) } }
    func removeDemo() async { await bulk { DemoData.remove($0) } }
    func wipeJournal() async {
        if active != nil { rest.stop(); active = nil }
        await bulk { DemoData.wipeJournal($0) }
    }

    private func bulk(_ work: (ModelContext) -> Void) async {
        // Даём индикатору появиться до работы на главном потоке.
        try? await Task.sleep(for: .milliseconds(80))
        save()
        work(context)
        await reindex()
    }

    func importBackup(_ backup: Backup, replacing: Bool) async throws {
        try? await Task.sleep(for: .milliseconds(80))
        save()
        if replacing, active != nil { rest.stop(); active = nil }
        invalidateLibrary()
        try backup.apply(to: context, replacing: replacing)
        invalidateLibrary()
        if replacing, let s = backup.settings { settings.data = s }
        await reindex()
    }

    // MARK: Старт

    func startEmpty() { begin(Workout(name: Self.defaultName())) }

    static func defaultName(_ date: Date = .now) -> String {
        switch Calendar.dune.component(.hour, from: date) {
        case 5..<12: return "Утренняя тренировка"
        case 12..<17: return "Дневная тренировка"
        case 17..<23: return "Вечерняя тренировка"
        default: return "Ночная тренировка"
        }
    }

    func start(day: ProgramDay) {
        guard active == nil else { isPresented = true; return }
        let w = Workout(name: day.name, programDayID: day.uid)
        context.insert(w)
        for (i, item) in day.orderedItems.enumerated() {
            guard let ex = exercise(item.exerciseID) else { continue }
            append(ex, to: w, order: i, sets: item.sets, reps: item.reps, rest: item.restSeconds, group: item.supersetGroup)
        }
        activate(w)
    }

    /// Повтор тренировки из истории с теми же упражнениями и числом подходов.
    func start(repeating s: SessionRecord) {
        guard active == nil else { isPresented = true; return }
        let w = Workout(name: s.name, programDayID: s.programDayID)
        context.insert(w)
        for (i, e) in s.exercises.enumerated() {
            guard let ex = exercise(e.exerciseID) else { continue }
            append(ex, to: w, order: i, sets: max(1, e.working.count), reps: e.working.first?.reps ?? 10, rest: settings.data.defaultRest, group: 0)
        }
        activate(w)
    }

    private func begin(_ w: Workout) {
        guard active == nil else { isPresented = true; return }
        context.insert(w)
        activate(w)
    }

    private func activate(_ w: Workout) {
        save()
        summary = nil
        livePR = nil
        livePRSets = []
        isClosing = false
        active = w
        isPresented = true
        rest.notificationsEnabled = settings.data.restNotifications
        if settings.data.restNotifications { RestTimer.requestPermission() }
    }

    // MARK: Упражнения

    @discardableResult
    private func append(_ ex: Exercise, to w: Workout, order: Int, sets: Int, reps: Int, rest: Int, group: Int) -> WorkoutExercise {
        let we = WorkoutExercise(order: order, exerciseID: ex.uid, nameSnapshot: ex.name, supersetGroup: group, restSeconds: rest)
        context.insert(we)
        we.workout = w
        let last = index.lastRecord(for: ex.uid, excluding: w.uid)?.record.working ?? []
        for i in 0..<max(1, sets) {
            let ref = i < last.count ? last[i] : last.last
            let s = SetEntry(order: i, weight: ref?.weight ?? 0, reps: reps > 0 ? reps : (ref?.reps ?? 0))
            context.insert(s)
            s.exercise = we
        }
        return we
    }

    func add(_ list: [Exercise], to w: Workout) {
        var order = (w.exercises.map(\.order).max() ?? -1) + 1
        for ex in list {
            append(ex, to: w, order: order, sets: 3, reps: 0, rest: settings.data.defaultRest, group: 0)
            order += 1
        }
        save()
    }

    func remove(_ we: WorkoutExercise, from w: Workout) {
        w.exercises.removeAll { $0.uid == we.uid }
        normalize(w)
        save()
        retire([we])
    }

    func move(_ we: WorkoutExercise, by delta: Int, in w: Workout) {
        var list = w.orderedExercises
        guard let i = list.firstIndex(where: { $0.uid == we.uid }), list.indices.contains(i + delta) else { return }
        list.swapAt(i, i + delta)
        for (n, e) in list.enumerated() where e.order != n { e.order = n }
        cleanSupersets(w)
        save()
    }

    func reorder(_ list: [WorkoutExercise], in w: Workout) {
        for (n, e) in list.enumerated() where e.order != n { e.order = n }
        cleanSupersets(w)
        save()
    }

    func replace(_ we: WorkoutExercise, with ex: Exercise, in w: Workout) {
        we.exerciseID = ex.uid
        we.nameSnapshot = ex.name
        let last = index.lastRecord(for: ex.uid, excluding: w.uid)?.record.working ?? []
        for (i, s) in we.orderedSets.enumerated() where !s.isCompleted {
            let ref = i < last.count ? last[i] : last.last
            s.weight = ref?.weight ?? 0
            if let r = ref?.reps { s.reps = r }
        }
        save()
    }

    private func normalize(_ w: Workout) {
        for (n, e) in w.orderedExercises.enumerated() where e.order != n { e.order = n }
        cleanSupersets(w)
    }

    func deleteExercise(_ id: UUID) async {
        guard let e = exercise(id) else { return }
        invalidateLibrary()
        context.delete(e)
        await reindex()
    }

    // MARK: Суперсеты

    func linkWithNext(_ we: WorkoutExercise, in w: Workout) {
        let list = w.orderedExercises
        guard let i = list.firstIndex(where: { $0.uid == we.uid }), i + 1 < list.count else { return }
        let next = list[i + 1]
        let group = we.supersetGroup != 0 ? we.supersetGroup
            : (next.supersetGroup != 0 ? next.supersetGroup : (list.map(\.supersetGroup).max() ?? 0) + 1)
        we.supersetGroup = group
        next.supersetGroup = group
        save()
    }

    func unlink(_ we: WorkoutExercise, in w: Workout) {
        we.supersetGroup = 0
        cleanSupersets(w)
        save()
    }

    /// Группа живёт, пока её упражнения стоят рядом и их не меньше двух.
    private func cleanSupersets(_ w: Workout) {
        let list = w.orderedExercises
        for (i, e) in list.enumerated() where e.supersetGroup != 0 {
            let left = i > 0 && list[i - 1].supersetGroup == e.supersetGroup
            let right = i + 1 < list.count && list[i + 1].supersetGroup == e.supersetGroup
            if !left && !right { e.supersetGroup = 0 }
        }
    }

    // MARK: Подходы

    func addSet(to we: WorkoutExercise) {
        let list = we.orderedSets
        let last = list.last
        let s = SetEntry(order: (last?.order ?? -1) + 1, weight: last?.weight ?? 0, reps: last?.reps ?? 0,
                         kind: last?.kind == .warmup ? .normal : (last?.kind ?? .normal))
        context.insert(s)
        s.exercise = we
        save()
    }

    func delete(_ s: SetEntry, from we: WorkoutExercise) {
        we.sets.removeAll { $0.uid == s.uid }
        for (n, e) in we.orderedSets.enumerated() where e.order != n { e.order = n }
        save()
        retire([s])
    }

    func fillFromLast(_ we: WorkoutExercise, in w: Workout) {
        guard let last = index.lastRecord(for: we.exerciseID, excluding: w.uid)?.record.working, !last.isEmpty else { return }
        let warmups = we.orderedSets.filter { $0.kind == .warmup }
        let working = we.orderedSets.filter { $0.kind != .warmup }
        for (i, ref) in last.enumerated() {
            if i < working.count {
                guard !working[i].isCompleted else { continue }
                working[i].weight = ref.weight
                working[i].reps = ref.reps
                working[i].kind = ref.kind
            } else {
                let s = SetEntry(order: warmups.count + i, weight: ref.weight, reps: ref.reps, kind: ref.kind)
                context.insert(s)
                s.exercise = we
            }
        }
        save()
    }

    /// Разминка 40 % × 8, 60 % × 5, 80 % × 2 от первого рабочего веса с округлением к доступным блинам.
    func generateWarmup(_ we: WorkoutExercise) {
        guard let work = we.orderedSets.first(where: { $0.kind.isWorking })?.weight, work > 0 else { return }
        let stale = we.orderedSets.filter { $0.kind == .warmup && !$0.isCompleted }
        we.sets.removeAll { s in stale.contains { $0.uid == s.uid } }
        retire(stale)
        let isBar = exercise(we.exerciseID)?.equipment == .barbell
        let plan = Warmup.plan(workKg: work, settings: settings.data, barbell: isBar)
        let done = we.orderedSets.filter { $0.kind == .warmup }
        let working = we.orderedSets.filter { $0.kind != .warmup }
        var order = done.count
        for p in plan {
            let s = SetEntry(order: order, weight: p.weight, reps: p.reps, kind: .warmup)
            context.insert(s)
            s.exercise = we
            order += 1
        }
        for s in working { s.order = order; order += 1 }
        save()
    }

    func toggle(_ s: SetEntry, of we: WorkoutExercise, in w: Workout, live: Bool) {
        if s.isCompleted {
            s.isCompleted = false
            s.completedAt = nil
            livePRSets.remove(s.uid)
            save()
            return
        }
        s.isCompleted = true
        s.completedAt = .now
        setTick += 1
        save()
        guard live else { return }
        detectPR(s, of: we, in: w)
        startRest(after: s, of: we, in: w)
    }

    private func startRest(after s: SetEntry, of we: WorkoutExercise, in w: Workout) {
        guard settings.data.autoRest, we.restSeconds > 0 else { return }
        if we.supersetGroup != 0 {
            let group = w.orderedExercises.filter { $0.supersetGroup == we.supersetGroup }
            if let last = group.last, last.uid != we.uid { return }
        }
        let seconds = s.kind == .warmup ? min(60, we.restSeconds) : we.restSeconds
        rest.notificationsEnabled = settings.data.restNotifications
        rest.start(seconds: seconds, title: nextTitle(after: we, in: w))
    }

    private func nextTitle(after we: WorkoutExercise, in w: Workout) -> String {
        if we.supersetGroup != 0,
           let open = w.orderedExercises.first(where: { $0.supersetGroup == we.supersetGroup && $0.sets.contains { !$0.isCompleted } }) {
            return open.nameSnapshot
        }
        if we.sets.contains(where: { !$0.isCompleted }) { return we.nameSnapshot }
        return w.orderedExercises.first { $0.sets.contains { !$0.isCompleted } }?.nameSnapshot ?? ""
    }

    private func detectPR(_ s: SetEntry, of we: WorkoutExercise, in w: Workout) {
        guard s.kind.isWorking, var best = index.snapshot.bests[we.exerciseID], best.sessions > 0 else { return }
        let tracking = exercise(we.exerciseID)?.tracking ?? .weighted
        let formula = settings.data.formula
        let earlier = w.exercises.filter { $0.exerciseID == we.exerciseID }.flatMap(\.sets)
            .filter { $0.isCompleted && $0.uid != s.uid && $0.kind.isWorking }
        for e in earlier {
            _ = IndexSnapshot.improve(&best, set: SetRecord(id: e.uid, kind: e.kind, weight: e.weight, reps: e.reps, rpe: nil), tracking: tracking, formula: formula)
        }
        let kinds = IndexSnapshot.improve(&best, set: SetRecord(id: s.uid, kind: s.kind, weight: s.weight, reps: s.reps, rpe: nil), tracking: tracking, formula: formula)
        guard !kinds.isEmpty else { return }
        livePRSets.insert(s.uid)
        livePR = LivePR(exerciseName: we.nameSnapshot, kinds: kinds, weight: s.weight, reps: s.reps,
                        oneRM: formula.estimate(weight: s.weight, reps: s.reps))
        prTick += 1
    }

    // MARK: Завершение

    func finish() async {
        guard let w = active else { return }
        rest.stop()
        w.endedAt = .now
        await reindex()
        guard let record = index.snapshot.byID[w.uid] else { return }
        let previous = index.sessions.first { s in
            guard s.id != record.id, s.date < record.date else { return false }
            if let day = record.programDayID { return s.programDayID == day }
            return s.name == record.name
        }
        summary = SessionSummary(record: record, previous: previous, prs: index.snapshot.prs.filter { $0.sessionID == record.id })
        active = nil
        dropUnfinished(w)
    }

    /// Чистит неотмеченные подходы уже после смены экрана: таблица не должна меняться, пока её убирают.
    /// В индекс они не попадают в любом случае.
    private func dropUnfinished(_ w: Workout) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard !w.isDeleted, w.modelContext != nil else { return }
            for e in w.exercises {
                let open = e.sets.filter { !$0.isCompleted }
                e.sets.removeAll { !$0.isCompleted }
                for s in open { context.delete(s) }
            }
            let empty = w.exercises.filter(\.sets.isEmpty)
            w.exercises.removeAll(where: \.sets.isEmpty)
            for e in empty { context.delete(e) }
            normalize(w)
            save()
        }
    }

    func closeSummary() {
        isPresented = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            summary = nil
        }
    }

    func discard() {
        guard let w = active else { return }
        rest.stop()
        isClosing = true
        isPresented = false
        Task { @MainActor in
            // Экран должен уйти до удаления моделей, которые он показывает.
            try? await Task.sleep(for: .milliseconds(500))
            active = nil
            context.delete(w)
            save()
            isClosing = false
        }
    }

    // MARK: История

    func workout(_ id: UUID) -> Workout? {
        ((try? context.fetch(FetchDescriptor<Workout>())) ?? []).first { $0.uid == id }
    }

    func deleteWorkout(_ id: UUID) async {
        guard let w = workout(id) else { return }
        context.delete(w)
        await reindex()
    }

    func duplicateWorkout(_ id: UUID, to date: Date = .now) async {
        guard let w = workout(id) else { return }
        let length = (w.endedAt ?? w.startedAt).timeIntervalSince(w.startedAt)
        let copy = Workout(name: w.name, startedAt: date, endedAt: date.addingTimeInterval(length), notes: w.notes, programDayID: w.programDayID)
        context.insert(copy)
        for e in w.orderedExercises {
            let ne = WorkoutExercise(order: e.order, exerciseID: e.exerciseID, nameSnapshot: e.nameSnapshot, note: e.note, supersetGroup: e.supersetGroup, restSeconds: e.restSeconds)
            context.insert(ne)
            ne.workout = copy
            for s in e.orderedSets {
                let ns = SetEntry(order: s.order, weight: s.weight, reps: s.reps, kind: s.kind, rpe: s.rpe, isCompleted: s.isCompleted, completedAt: date)
                context.insert(ns)
                ns.exercise = ne
            }
        }
        await reindex()
    }

    func finishEditing(_ w: Workout) async {
        await reindex()
        dropUnfinished(w)
    }

    @discardableResult
    func saveTemplate(from record: SessionRecord, name: String) -> ProgramDay {
        let day = ProgramDay(name: name)
        context.insert(day)
        for (i, e) in record.exercises.enumerated() {
            let item = TemplateItem(order: i, exerciseID: e.exerciseID, sets: max(1, e.working.count), reps: e.working.first?.reps ?? 10, restSeconds: settings.data.defaultRest)
            context.insert(item)
            item.day = day
        }
        save()
        return day
    }

    // MARK: Сплит

    func nextDay(in programs: [Program]) -> ProgramDay? {
        guard let program = programs.first(where: \.isActive) else { return nil }
        let days = program.orderedDays
        guard !days.isEmpty else { return nil }
        let ids = Set(days.map(\.uid))
        guard let last = index.sessions.first(where: { $0.programDayID.map(ids.contains) ?? false }),
              let i = days.firstIndex(where: { $0.uid == last.programDayID }) else { return days.first }
        return days[(i + 1) % days.count]
    }

    // MARK: Вес тела

    func addBody(weight: Double, date: Date, note: String) async {
        context.insert(BodyEntry(date: date, weight: weight, note: note))
        await reindex()
    }

    func deleteBody(_ id: UUID) async {
        let all = (try? context.fetch(FetchDescriptor<BodyEntry>())) ?? []
        if let e = all.first(where: { $0.uid == id }) { context.delete(e) }
        await reindex()
    }
}

enum Warmup {
    static func plan(workKg: Double, settings: SettingsData, barbell: Bool) -> [(weight: Double, reps: Int)] {
        let unit = settings.unit
        let work = unit.fromKg(workKg)
        let step = max(0.5, (settings.plates.min() ?? 1.25) * 2)
        return [(0.4, 8), (0.6, 5), (0.8, 2)].map { share, reps in
            var v = (work * share / step).rounded() * step
            if barbell { v = max(v, settings.barWeight) }
            return (unit.toKg(v), reps)
        }
    }
}

enum PlateMath {
    struct Result: Equatable {
        /// Блины на одну сторону, от тяжёлых к лёгким.
        var perSide: [Double]
        /// Сколько веса не удалось набрать (в единицах интерфейса).
        var leftover: Double
    }

    static func solve(total: Double, bar: Double, plates: [Double]) -> Result {
        var side = (total - bar) / 2
        guard side > 0 else { return Result(perSide: [], leftover: min(0, total - bar)) }
        var out: [Double] = []
        for p in plates.sorted(by: >) where p > 0 {
            while side + 0.0001 >= p && out.count < 14 {
                out.append(p)
                side -= p
            }
        }
        return Result(perSide: out, leftover: max(0, side * 2))
    }
}
