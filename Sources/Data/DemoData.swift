import Foundation
import SwiftData

/// Повторяемый генератор: демо выглядит одинаково при каждом запуске.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

enum DemoData {
    /// По префиксу uid демо-записи отличимы от настоящих.
    private static let prefix = "DE300000"

    static func isDemo(_ id: UUID) -> Bool { id.uuidString.hasPrefix(prefix) }

    private static func newID() -> UUID {
        UUID(uuidString: prefix + UUID().uuidString.dropFirst(8)) ?? UUID()
    }

    private struct Lift { let slug: String; let start: Double; let gain: Double; let step: Double; let sets: Int; let reps: Int }

    private static let days: [(String, [Lift])] = [
        ("Push: грудь, плечи, трицепс", [
            Lift(slug: "bench-press", start: 75, gain: 17.5, step: 2.5, sets: 4, reps: 6),
            Lift(slug: "db-incline-bench", start: 26, gain: 8, step: 2, sets: 3, reps: 10),
            Lift(slug: "overhead-press", start: 42.5, gain: 10, step: 2.5, sets: 3, reps: 8),
            Lift(slug: "lateral-raise", start: 9, gain: 3, step: 1, sets: 4, reps: 15),
            Lift(slug: "rope-pushdown", start: 25, gain: 10, step: 2.5, sets: 3, reps: 12)]),
        ("Pull: спина, бицепс", [
            Lift(slug: "pull-up", start: 0, gain: 12.5, step: 2.5, sets: 4, reps: 8),
            Lift(slug: "barbell-row", start: 65, gain: 17.5, step: 2.5, sets: 4, reps: 8),
            Lift(slug: "seated-row", start: 55, gain: 15, step: 5, sets: 3, reps: 10),
            Lift(slug: "face-pull", start: 20, gain: 7.5, step: 2.5, sets: 3, reps: 15),
            Lift(slug: "barbell-curl", start: 30, gain: 7.5, step: 2.5, sets: 3, reps: 10)]),
        ("Legs: ноги и пресс", [
            Lift(slug: "back-squat", start: 95, gain: 30, step: 2.5, sets: 4, reps: 6),
            Lift(slug: "romanian-deadlift", start: 80, gain: 25, step: 5, sets: 3, reps: 8),
            Lift(slug: "leg-press", start: 160, gain: 60, step: 10, sets: 3, reps: 12),
            Lift(slug: "lying-leg-curl", start: 35, gain: 12.5, step: 2.5, sets: 3, reps: 12),
            Lift(slug: "standing-calf", start: 60, gain: 25, step: 5, sets: 4, reps: 15),
            Lift(slug: "hanging-leg-raise", start: 0, gain: 0, step: 1, sets: 3, reps: 12)])
    ]

    static func install(_ context: ModelContext, now: Date = .now) {
        remove(context)
        var rng = SeededRandom(20_26)
        let cal = Calendar.dune
        let names = Dictionary(ExerciseSeed.rows.map { ($0.slug, $0) }, uniquingKeysWith: { a, _ in a })
        let total = 122
        let start = cal.startOfDay(for: cal.adding(days: -total, to: now))
        var n = 0

        for offset in 0..<total {
            let date = cal.adding(days: offset, to: start)
            let weekday = cal.component(.weekday, from: date)
            guard [2, 4, 6].contains(weekday) else { continue }
            if Double.random(in: 0...1, using: &rng) < 0.05 { continue }
            let progress = Double(offset) / Double(total)
            let dayIndex = n % 3
            let begin = date.addingTimeInterval(Double(Int.random(in: 17 * 60...19 * 60 + 30, using: &rng)) * 60)
            let minutes = Double.random(in: 52...78, using: &rng)
            let w = Workout(uid: newID(), name: days[dayIndex].0, startedAt: begin, endedAt: begin.addingTimeInterval(minutes * 60),
                            programDayID: ExerciseSeed.id("day-ppl-\(dayIndex)"))
            context.insert(w)
            var clock = begin.addingTimeInterval(240)
            for (i, lift) in days[dayIndex].1.enumerated() {
                let e = WorkoutExercise(uid: newID(), order: i, exerciseID: ExerciseSeed.id(lift.slug), nameSnapshot: names[lift.slug]?.name ?? "")
                context.insert(e)
                e.workout = w
                // Нелинейный рост с разгрузкой каждую пятую неделю.
                let deload = (offset / 7) % 5 == 4 ? 0.9 : 1.0
                let level = (lift.start + lift.gain * pow(progress, 0.8)) * deload
                let weight = max(0, (level / lift.step).rounded() * lift.step)
                var order = 0
                if i == 0 && weight > 40 {
                    for (share, reps) in [(0.4, 8), (0.6, 5), (0.8, 2)] {
                        add(context, to: e, order: order, weight: max(20, (weight * share / 2.5).rounded() * 2.5), reps: reps, kind: .warmup, rpe: nil, at: clock)
                        order += 1
                        clock.addTimeInterval(70)
                    }
                }
                for s in 0..<lift.sets {
                    let fatigue = s >= 2 ? Int.random(in: 0...2, using: &rng) : 0
                    let bonus = s == 0 ? Int.random(in: 0...2, using: &rng) : 0
                    let last = s == lift.sets - 1
                    let kind: SetKind = last && Double.random(in: 0...1, using: &rng) < 0.12 ? .failure : .normal
                    add(context, to: e, order: order, weight: weight, reps: max(3, lift.reps + bonus - fatigue), kind: kind,
                        rpe: min(10, 7 + Double(s) * 0.5 + (kind == .failure ? 1.5 : 0)), at: clock)
                    order += 1
                    clock.addTimeInterval(Double.random(in: 110...190, using: &rng))
                }
            }
            n += 1
        }

        for offset in 0..<total where Double.random(in: 0...1, using: &rng) < 0.72 {
            let date = cal.adding(days: offset, to: start).addingTimeInterval(8 * 3600 + Double.random(in: 0...2400, using: &rng))
            let p = Double(offset) / Double(total)
            let trend = 84.2 - 4.6 * p + 0.5 * sin(p * 14)
            let value = ((trend + Double.random(in: -0.55...0.55, using: &rng)) * 10).rounded() / 10
            context.insert(BodyEntry(uid: newID(), date: date, weight: value, note: offset % 30 == 0 ? "Контрольный замер" : ""))
        }

        let measures: [(MeasureKind, Double, Double)] = [(.chest, 101, 3), (.waist, 88, -5), (.biceps, 36, 1.6), (.shoulders, 118, 3.5), (.thighs, 58, 1.5), (.calves, 38, 0.6), (.bodyFat, 19.5, -4)]
        for (kind, base, delta) in measures {
            for step in 0..<9 {
                let date = cal.adding(days: step * 15, to: start).addingTimeInterval(8 * 3600)
                let value = base + delta * Double(step) / 8 + Double.random(in: -0.25...0.25, using: &rng)
                context.insert(MeasureEntry(uid: newID(), date: date, kind: kind, value: (value * 10).rounded() / 10))
            }
        }
        try? context.save()
    }

    private static func add(_ context: ModelContext, to e: WorkoutExercise, order: Int, weight: Double, reps: Int, kind: SetKind, rpe: Double?, at date: Date) {
        let s = SetEntry(uid: newID(), order: order, weight: weight, reps: reps, kind: kind, rpe: rpe, isCompleted: true, completedAt: date)
        context.insert(s)
        s.exercise = e
    }

    static func remove(_ context: ModelContext) {
        for w in (try? context.fetch(FetchDescriptor<Workout>())) ?? [] where isDemo(w.uid) { context.delete(w) }
        for b in (try? context.fetch(FetchDescriptor<BodyEntry>())) ?? [] where isDemo(b.uid) { context.delete(b) }
        for m in (try? context.fetch(FetchDescriptor<MeasureEntry>())) ?? [] where isDemo(m.uid) { context.delete(m) }
        try? context.save()
    }

    /// Удаляет тренировки, вес и замеры. Упражнения и программы остаются.
    static func wipeJournal(_ context: ModelContext) {
        for w in (try? context.fetch(FetchDescriptor<Workout>())) ?? [] { context.delete(w) }
        for b in (try? context.fetch(FetchDescriptor<BodyEntry>())) ?? [] { context.delete(b) }
        for m in (try? context.fetch(FetchDescriptor<MeasureEntry>())) ?? [] { context.delete(m) }
        try? context.save()
    }
}
