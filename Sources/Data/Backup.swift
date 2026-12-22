import Foundation
import SwiftData

struct Backup: Codable {
    static let currentVersion = 1

    struct ExerciseDTO: Codable { var uid: UUID; var slug, name, equipment, primary, secondary, tracking, notes: String; var isCustom, isArchived: Bool; var createdAt: Date }
    struct ItemDTO: Codable { var uid: UUID; var order: Int; var exerciseID: UUID; var sets, reps, restSeconds, supersetGroup: Int }
    struct DayDTO: Codable { var uid: UUID; var name: String; var order: Int; var createdAt: Date; var items: [ItemDTO] }
    struct ProgramDTO: Codable { var uid: UUID; var name, detail: String; var order: Int; var isActive, isBuiltIn: Bool; var days: [DayDTO] }
    struct SetDTO: Codable { var uid: UUID; var order: Int; var weight: Double; var reps: Int; var kind: String; var rpe: Double?; var isCompleted: Bool; var completedAt: Date? }
    struct WorkoutExerciseDTO: Codable { var uid: UUID; var order: Int; var exerciseID: UUID; var name, note: String; var supersetGroup, restSeconds: Int; var sets: [SetDTO] }
    struct WorkoutDTO: Codable { var uid: UUID; var name: String; var startedAt: Date; var endedAt: Date?; var notes: String; var programDayID: UUID?; var exercises: [WorkoutExerciseDTO] }
    struct BodyDTO: Codable { var uid: UUID; var date: Date; var weight: Double; var note: String }
    struct MeasureDTO: Codable { var uid: UUID; var date: Date; var kind: String; var value: Double }

    var version: Int
    var exportedAt: Date
    var settings: SettingsData?
    var exercises: [ExerciseDTO]
    var programs: [ProgramDTO]
    var templates: [DayDTO]
    var workouts: [WorkoutDTO]
    var body: [BodyDTO]
    var measures: [MeasureDTO]

    // MARK: Экспорт

    static func make(_ context: ModelContext, settings: SettingsData) throws -> Backup {
        func day(_ d: ProgramDay) -> DayDTO {
            DayDTO(uid: d.uid, name: d.name, order: d.order, createdAt: d.createdAt, items: d.orderedItems.map {
                ItemDTO(uid: $0.uid, order: $0.order, exerciseID: $0.exerciseID, sets: $0.sets, reps: $0.reps, restSeconds: $0.restSeconds, supersetGroup: $0.supersetGroup)
            })
        }
        func sets(_ e: WorkoutExercise) -> [SetDTO] {
            e.orderedSets.map { SetDTO(uid: $0.uid, order: $0.order, weight: $0.weight, reps: $0.reps, kind: $0.kindRaw, rpe: $0.rpe, isCompleted: $0.isCompleted, completedAt: $0.completedAt) }
        }
        let exercises = try context.fetch(FetchDescriptor<Exercise>()).map {
            ExerciseDTO(uid: $0.uid, slug: $0.slug, name: $0.name, equipment: $0.equipmentRaw, primary: $0.primaryRaw, secondary: $0.secondaryRaw,
                        tracking: $0.trackingRaw, notes: $0.notes, isCustom: $0.isCustom, isArchived: $0.isArchived, createdAt: $0.createdAt)
        }
        let programs = try context.fetch(FetchDescriptor<Program>()).map {
            ProgramDTO(uid: $0.uid, name: $0.name, detail: $0.detail, order: $0.order, isActive: $0.isActive, isBuiltIn: $0.isBuiltIn, days: $0.orderedDays.map(day))
        }
        let templates = try context.fetch(FetchDescriptor<ProgramDay>()).filter { $0.program == nil }.map(day)
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).filter { $0.endedAt != nil }.map { w in
            WorkoutDTO(uid: w.uid, name: w.name, startedAt: w.startedAt, endedAt: w.endedAt, notes: w.notes, programDayID: w.programDayID, exercises: w.orderedExercises.map { e in
                WorkoutExerciseDTO(uid: e.uid, order: e.order, exerciseID: e.exerciseID, name: e.nameSnapshot, note: e.note, supersetGroup: e.supersetGroup, restSeconds: e.restSeconds, sets: sets(e))
            })
        }
        let body = try context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date)])).map { BodyDTO(uid: $0.uid, date: $0.date, weight: $0.weight, note: $0.note) }
        let measures = try context.fetch(FetchDescriptor<MeasureEntry>(sortBy: [SortDescriptor(\.date)])).map { MeasureDTO(uid: $0.uid, date: $0.date, kind: $0.kindRaw, value: $0.value) }
        return Backup(version: currentVersion, exportedAt: .now, settings: settings, exercises: exercises, programs: programs,
                      templates: templates, workouts: workouts, body: body, measures: measures)
    }

    func write() throws -> URL {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("DuneLift-\(Fmt.iso(.now)).json")
        try encoder.encode(self).write(to: url, options: .atomic)
        return url
    }

    static func read(_ url: URL) throws -> Backup {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(Backup.self, from: Data(contentsOf: url))
        guard backup.version <= currentVersion else { throw BackupError.newerVersion }
        return backup
    }

    // MARK: Импорт

    /// Замена очищает базу целиком; объединение добавляет только записи с новыми uid.
    func apply(to context: ModelContext, replacing: Bool) throws {
        if replacing {
            for p in try context.fetch(FetchDescriptor<Program>()) { context.delete(p) }
            for d in try context.fetch(FetchDescriptor<ProgramDay>()) where d.program == nil { context.delete(d) }
            for e in try context.fetch(FetchDescriptor<Exercise>()) { context.delete(e) }
            DemoData.wipeJournal(context)
            try context.save()
        }
        let haveExercises = Set(try context.fetch(FetchDescriptor<Exercise>()).map(\.uid))
        for d in exercises where !haveExercises.contains(d.uid) {
            let e = Exercise(uid: d.uid, slug: d.slug, name: d.name, equipment: Equipment(rawValue: d.equipment) ?? .other,
                             primary: Muscle(rawValue: d.primary) ?? .chest, tracking: Tracking(rawValue: d.tracking) ?? .weighted,
                             notes: d.notes, isCustom: d.isCustom, isArchived: d.isArchived, createdAt: d.createdAt)
            e.secondaryRaw = d.secondary
            context.insert(e)
        }

        let currentPrograms = try context.fetch(FetchDescriptor<Program>())
        let havePrograms = Set(currentPrograms.map(\.uid))
        let hasActive = currentPrograms.contains(where: \.isActive)
        let haveDays = Set(try context.fetch(FetchDescriptor<ProgramDay>()).map(\.uid))
        for d in programs where !havePrograms.contains(d.uid) {
            let p = Program(uid: d.uid, name: d.name, detail: d.detail, order: d.order, isActive: d.isActive && !hasActive, isBuiltIn: d.isBuiltIn)
            context.insert(p)
            for day in d.days { insert(day, program: p, context) }
        }
        for d in templates where !haveDays.contains(d.uid) { insert(d, program: nil, context) }

        let haveWorkouts = Set(try context.fetch(FetchDescriptor<Workout>()).map(\.uid))
        for d in workouts where !haveWorkouts.contains(d.uid) {
            let w = Workout(uid: d.uid, name: d.name, startedAt: d.startedAt, endedAt: d.endedAt ?? d.startedAt, notes: d.notes, programDayID: d.programDayID)
            context.insert(w)
            for ed in d.exercises {
                let e = WorkoutExercise(uid: ed.uid, order: ed.order, exerciseID: ed.exerciseID, nameSnapshot: ed.name, note: ed.note, supersetGroup: ed.supersetGroup, restSeconds: ed.restSeconds)
                context.insert(e)
                e.workout = w
                for sd in ed.sets {
                    let s = SetEntry(uid: sd.uid, order: sd.order, weight: sd.weight, reps: sd.reps, kind: SetKind(rawValue: sd.kind) ?? .normal, rpe: sd.rpe, isCompleted: sd.isCompleted, completedAt: sd.completedAt)
                    context.insert(s)
                    s.exercise = e
                }
            }
        }
        let haveBody = Set(try context.fetch(FetchDescriptor<BodyEntry>()).map(\.uid))
        for d in body where !haveBody.contains(d.uid) { context.insert(BodyEntry(uid: d.uid, date: d.date, weight: d.weight, note: d.note)) }
        let haveMeasures = Set(try context.fetch(FetchDescriptor<MeasureEntry>()).map(\.uid))
        for d in measures where !haveMeasures.contains(d.uid) {
            guard let kind = MeasureKind(rawValue: d.kind) else { continue }
            context.insert(MeasureEntry(uid: d.uid, date: d.date, kind: kind, value: d.value))
        }
        try context.save()
    }

    private func insert(_ d: DayDTO, program: Program?, _ context: ModelContext) {
        let day = ProgramDay(uid: d.uid, name: d.name, order: d.order, createdAt: d.createdAt)
        context.insert(day)
        day.program = program
        for i in d.items {
            let item = TemplateItem(uid: i.uid, order: i.order, exerciseID: i.exerciseID, sets: i.sets, reps: i.reps, restSeconds: i.restSeconds, supersetGroup: i.supersetGroup)
            context.insert(item)
            item.day = day
        }
    }

    // MARK: CSV

    static func csv(_ sessions: [SessionRecord], unit: WeightUnit) throws -> URL {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        func n(_ v: Double) -> String { String(format: "%.2f", v) }
        var out = "\u{FEFF}Дата,Тренировка,Упражнение,Мышца,Подход,Тип,Вес (\(unit.title)),Повторы или секунды,RPE,Заметка\n"
        for s in sessions.reversed() {
            for e in s.exercises {
                for (i, set) in e.sets.enumerated() {
                    let cells = [Fmt.isoTime(s.date), q(s.name), q(e.name), q(e.primary.title), "\(i + 1)", q(set.kind.title),
                                 n(unit.fromKg(set.weight)), "\(set.reps)", set.rpe.map { String(format: "%.1f", $0) } ?? "", q(s.notes)]
                    out += cells.joined(separator: ",") + "\n"
                }
            }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("DuneLift-\(Fmt.iso(.now)).csv")
        try out.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

enum BackupError: LocalizedError {
    case newerVersion
    var errorDescription: String? { "Файл создан более новой версией DuneLift." }
}
