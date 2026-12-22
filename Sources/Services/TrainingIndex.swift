import Foundation
import Observation
import SwiftData

// Снимки тренировок в значимых типах. Экраны и графики читают их, не трогая SwiftData в body.

struct SetRecord: Sendable, Hashable, Identifiable {
    var id: UUID
    var kind: SetKind
    var weight: Double
    var reps: Int
    var rpe: Double?
}

struct ExerciseRecord: Sendable, Hashable, Identifiable {
    var id: UUID
    var exerciseID: UUID
    var name: String
    var primary: Muscle
    var secondary: [Muscle]
    var tracking: Tracking
    var sets: [SetRecord]

    var working: [SetRecord] { sets.filter { $0.kind.isWorking } }
    var tonnage: Double {
        tracking == .timed ? 0 : working.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
    var maxWeight: Double { working.map(\.weight).max() ?? 0 }
    var totalReps: Int { working.reduce(0) { $0 + $1.reps } }
    var bestReps: Int { working.map(\.reps).max() ?? 0 }
    func bestOneRM(_ f: OneRMFormula) -> Double {
        tracking == .timed ? 0 : (working.map { f.estimate(weight: $0.weight, reps: $0.reps) }.max() ?? 0)
    }
    func summary(_ unit: WeightUnit) -> String {
        working.map { s in
            if tracking == .timed { return "\(s.reps) с" }
            return s.weight > 0 ? "\(Fmt.weight(s.weight, unit))×\(s.reps)" : "\(s.reps)"
        }.joined(separator: ", ")
    }
}

struct SessionRecord: Sendable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var date: Date
    var duration: Double
    var notes: String
    var programDayID: UUID?
    var exercises: [ExerciseRecord]
    var tonnage: Double
    var workingSets: Int
    var muscles: [Muscle]
}

struct ExerciseBest: Sendable {
    var maxWeight: Double = 0
    var oneRM: Double = 0
    var volume: Double = 0
    var reps: Int = 0
    var sessions: Int = 0
}

struct PRRecord: Sendable, Hashable, Identifiable {
    var id: UUID
    var sessionID: UUID
    var exerciseID: UUID
    var name: String
    var date: Date
    var kinds: [PRKind]
    var weight: Double
    var reps: Int
    var oneRM: Double
    var previousOneRM: Double
    var previousMaxWeight: Double
    var tracking: Tracking
}

struct ExercisePoint: Sendable, Identifiable {
    var id: UUID
    var date: Date
    var record: ExerciseRecord
}

struct DayStat: Sendable {
    var tonnage: Double = 0
    var sets: Int = 0
    var sessions: [UUID] = []
}

struct WeekStat: Sendable, Identifiable {
    var start: Date
    var sessions: Int = 0
    var tonnage: Double = 0
    var sets: Int = 0
    var id: Date { start }
}

struct BodyPoint: Sendable, Identifiable {
    var id: UUID
    var date: Date
    var weight: Double
    var ema: Double
    var note: String
}

struct IndexSnapshot: Sendable {
    var sessions: [SessionRecord] = []            // новые сверху
    var byID: [UUID: SessionRecord] = [:]
    var history: [UUID: [ExercisePoint]] = [:]    // старые сверху
    var bests: [UUID: ExerciseBest] = [:]
    var prs: [PRRecord] = []                      // новые сверху
    var setPRs: [UUID: [PRKind]] = [:]
    var days: [Date: DayStat] = [:]
    var weeks: [Date: WeekStat] = [:]
    var peakDayTonnage: Double = 0

    static func build(_ input: [SessionRecord], formula: OneRMFormula) -> IndexSnapshot {
        var s = IndexSnapshot()
        let cal = Calendar.dune
        let ascending = input.sorted { $0.date < $1.date }
        for session in ascending {
            s.byID[session.id] = session
            let day = cal.startOfDay(for: session.date)
            s.days[day, default: DayStat()].tonnage += session.tonnage
            s.days[day, default: DayStat()].sets += session.workingSets
            s.days[day, default: DayStat()].sessions.append(session.id)
            let week = cal.startOfWeek(session.date)
            var stat = s.weeks[week] ?? WeekStat(start: week)
            stat.sessions += 1
            stat.tonnage += session.tonnage
            stat.sets += session.workingSets
            s.weeks[week] = stat

            for ex in session.exercises {
                s.history[ex.exerciseID, default: []].append(ExercisePoint(id: ex.id, date: session.date, record: ex))
                var best = s.bests[ex.exerciseID] ?? ExerciseBest()
                let before = best
                var kinds: [PRKind] = []
                var top: SetRecord?
                for set in ex.working {
                    let found = Self.improve(&best, set: set, tracking: ex.tracking, formula: formula)
                    if before.sessions > 0 && !found.isEmpty {
                        s.setPRs[set.id] = found
                        for k in found where !kinds.contains(k) { kinds.append(k) }
                        if top == nil || found.contains(.oneRM) || found.contains(.reps) { top = set }
                    }
                }
                best.sessions += 1
                s.bests[ex.exerciseID] = best
                if let top, !kinds.isEmpty {
                    s.prs.append(PRRecord(
                        id: ex.id, sessionID: session.id, exerciseID: ex.exerciseID, name: ex.name, date: session.date,
                        kinds: PRKind.allCases.filter(kinds.contains), weight: top.weight, reps: top.reps, oneRM: best.oneRM,
                        previousOneRM: before.oneRM, previousMaxWeight: before.maxWeight, tracking: ex.tracking
                    ))
                }
            }
        }
        s.sessions = ascending.reversed()
        s.prs.reverse()
        s.peakDayTonnage = s.days.values.map(\.tonnage).max() ?? 0
        return s
    }

    /// Обновляет лучшие результаты и возвращает побитые категории.
    static func improve(_ best: inout ExerciseBest, set: SetRecord, tracking: Tracking, formula: OneRMFormula) -> [PRKind] {
        guard set.reps > 0 else { return [] }
        var kinds: [PRKind] = []
        if set.weight > 0 && tracking != .timed {
            let rm = formula.estimate(weight: set.weight, reps: set.reps)
            let volume = set.weight * Double(set.reps)
            if rm > best.oneRM + 0.01 { best.oneRM = rm; kinds.append(.oneRM) }
            if set.weight > best.maxWeight + 0.01 { best.maxWeight = set.weight; kinds.append(.maxWeight) }
            if volume > best.volume + 0.01 { best.volume = volume; kinds.append(.volume) }
        } else if set.reps > best.reps {
            best.reps = set.reps
            kinds.append(.reps)
        }
        return kinds
    }
}

struct ExerciseMeta: Sendable {
    var name: String
    var primary: Muscle
    var secondary: [Muscle]
    var tracking: Tracking
}

@Observable
final class TrainingIndex {
    private(set) var snapshot = IndexSnapshot()
    private(set) var body: [BodyPoint] = []
    private(set) var isReady = false
    @ObservationIgnored private var generation = 0

    var sessions: [SessionRecord] { snapshot.sessions }

    // MARK: Построение

    /// Полная перестройка в фоне. Контекст перед вызовом сохраняется.
    @MainActor
    func rebuild(container: ModelContainer, formula: OneRMFormula) async {
        generation += 1
        let current = generation
        let result = await Task.detached(priority: .userInitiated) { () -> (IndexSnapshot, [BodyPoint]) in
            let context = ModelContext(container)
            let meta = Self.meta(context)
            let workouts = (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? []
            let records = workouts.filter { $0.endedAt != nil }.map { Self.record($0, meta: meta) }
            let entries = (try? context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
            return (IndexSnapshot.build(records, formula: formula), Self.smooth(entries))
        }.value
        guard current == generation else { return }
        snapshot = result.0
        body = result.1
        isReady = true
    }

    static func meta(_ context: ModelContext) -> [UUID: ExerciseMeta] {
        let all = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        return Dictionary(all.map { ($0.uid, ExerciseMeta(name: $0.name, primary: $0.primary, secondary: $0.secondary, tracking: $0.tracking)) },
                          uniquingKeysWith: { a, _ in a })
    }

    static func record(_ w: Workout, meta: [UUID: ExerciseMeta]) -> SessionRecord {
        var exercises: [ExerciseRecord] = []
        for e in w.orderedExercises {
            let m = meta[e.exerciseID]
            let sets = e.orderedSets.filter(\.isCompleted).map {
                SetRecord(id: $0.uid, kind: $0.kind, weight: $0.weight, reps: $0.reps, rpe: $0.rpe)
            }
            guard !sets.isEmpty else { continue }
            exercises.append(ExerciseRecord(
                id: e.uid, exerciseID: e.exerciseID, name: m?.name ?? e.nameSnapshot,
                primary: m?.primary ?? .chest, secondary: m?.secondary ?? [], tracking: m?.tracking ?? .weighted, sets: sets
            ))
        }
        var muscles: [Muscle] = []
        for e in exercises where !muscles.contains(e.primary) { muscles.append(e.primary) }
        return SessionRecord(
            id: w.uid, name: w.name, date: w.startedAt,
            duration: max(0, (w.endedAt ?? w.startedAt).timeIntervalSince(w.startedAt)),
            notes: w.notes, programDayID: w.programDayID, exercises: exercises,
            tonnage: exercises.reduce(0) { $0 + $1.tonnage },
            workingSets: exercises.reduce(0) { $0 + $1.working.count },
            muscles: muscles
        )
    }

    /// Экспоненциальное среднее с окном 7 дней, устойчивое к пропускам дней.
    static func smooth(_ entries: [BodyEntry]) -> [BodyPoint] {
        var out: [BodyPoint] = []
        out.reserveCapacity(entries.count)
        let alpha = 2.0 / 8.0
        for e in entries {
            var ema = e.weight
            if let last = out.last {
                let days = max(0.25, e.date.timeIntervalSince(last.date) / 86_400)
                let k = 1 - pow(1 - alpha, days)
                ema = last.ema + (e.weight - last.ema) * k
            }
            out.append(BodyPoint(id: e.uid, date: e.date, weight: e.weight, ema: ema, note: e.note))
        }
        return out
    }

    // MARK: Запросы

    func lastRecord(for exerciseID: UUID, excluding sessionID: UUID? = nil, before: Date? = nil) -> ExercisePoint? {
        guard let list = snapshot.history[exerciseID] else { return nil }
        return list.last { p in
            if let before, p.date >= before { return false }
            if let sessionID, snapshot.byID[sessionID]?.exercises.contains(where: { $0.id == p.id }) == true { return false }
            return true
        }
    }

    /// Подходы на мышцу за период: основная 1, вторичная 0,5.
    func muscleSets(from start: Date, to end: Date = .distantFuture) -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for s in snapshot.sessions where s.date >= start && s.date < end {
            for e in s.exercises {
                let n = Double(e.working.count)
                out[e.primary, default: 0] += n
                for m in e.secondary { out[m, default: 0] += n * 0.5 }
            }
        }
        return out
    }

    func week(_ date: Date) -> WeekStat {
        let start = Calendar.dune.startOfWeek(date)
        return snapshot.weeks[start] ?? WeekStat(start: start)
    }

    /// Недель подряд с выполненной целью; текущая неделя засчитывается, когда цель уже закрыта.
    func streak(goal: Int, now: Date = .now) -> Int {
        let cal = Calendar.dune
        var cursor = cal.startOfWeek(now)
        var count = 0
        if week(cursor).sessions >= goal { count += 1 }
        cursor = cal.startOfWeek(cal.adding(days: -3, to: cursor))
        while week(cursor).sessions >= goal {
            count += 1
            cursor = cal.startOfWeek(cal.adding(days: -3, to: cursor))
        }
        return count
    }

    func bodyWeight(at date: Date) -> Double? {
        guard let first = body.first else { return nil }
        return body.last { $0.date <= date }?.ema ?? first.ema
    }
}

enum Trend {
    /// Наклон методом наименьших квадратов, единиц в неделю.
    static func weeklySlope(_ points: [(Date, Double)]) -> Double? {
        guard points.count >= 3, let first = points.first else { return nil }
        let xs = points.map { $0.0.timeIntervalSince(first.0) / 604_800 }
        let ys = points.map(\.1)
        let mx = xs.reduce(0, +) / Double(xs.count), my = ys.reduce(0, +) / Double(ys.count)
        var numerator = 0.0, denominator = 0.0
        for (x, y) in zip(xs, ys) {
            numerator += (x - mx) * (y - my)
            denominator += (x - mx) * (x - mx)
        }
        return denominator > 0.0001 ? numerator / denominator : nil
    }
}
