import Foundation
import SwiftData

// Связи между сущностями держатся на uid: удаление упражнения не ломает историю, а бэкап остаётся плоским.

@Model
final class Exercise {
    @Attribute(.unique) var uid: UUID
    var slug: String
    var name: String
    var equipmentRaw: String
    var primaryRaw: String
    var secondaryRaw: String
    var trackingRaw: String
    var notes: String
    var isCustom: Bool
    var isArchived: Bool
    var createdAt: Date

    init(uid: UUID = UUID(), slug: String = "", name: String, equipment: Equipment, primary: Muscle,
         secondary: [Muscle] = [], tracking: Tracking = .weighted, notes: String = "",
         isCustom: Bool = false, isArchived: Bool = false, createdAt: Date = .now) {
        self.uid = uid
        self.slug = slug
        self.name = name
        self.equipmentRaw = equipment.rawValue
        self.primaryRaw = primary.rawValue
        self.secondaryRaw = secondary.map(\.rawValue).joined(separator: ",")
        self.trackingRaw = tracking.rawValue
        self.notes = notes
        self.isCustom = isCustom
        self.isArchived = isArchived
        self.createdAt = createdAt
    }
}

extension Exercise {
    var equipment: Equipment {
        get { Equipment(rawValue: equipmentRaw) ?? .other }
        set { equipmentRaw = newValue.rawValue }
    }
    var primary: Muscle {
        get { Muscle(rawValue: primaryRaw) ?? .chest }
        set { primaryRaw = newValue.rawValue }
    }
    var secondary: [Muscle] {
        get { secondaryRaw.split(separator: ",").compactMap { Muscle(rawValue: String($0)) } }
        set { secondaryRaw = newValue.map(\.rawValue).joined(separator: ",") }
    }
    var tracking: Tracking {
        get { Tracking(rawValue: trackingRaw) ?? .weighted }
        set { trackingRaw = newValue.rawValue }
    }
}

@Model
final class Program {
    @Attribute(.unique) var uid: UUID
    var name: String
    var detail: String
    var order: Int
    var isActive: Bool
    var isBuiltIn: Bool
    @Relationship(deleteRule: .cascade, inverse: \ProgramDay.program) var days: [ProgramDay] = []

    init(uid: UUID = UUID(), name: String, detail: String = "", order: Int = 0, isActive: Bool = false, isBuiltIn: Bool = false) {
        self.uid = uid
        self.name = name
        self.detail = detail
        self.order = order
        self.isActive = isActive
        self.isBuiltIn = isBuiltIn
    }
}

extension Program {
    var orderedDays: [ProgramDay] { days.sorted { $0.order < $1.order } }
}

/// День программы. Без программы это самостоятельный шаблон.
@Model
final class ProgramDay {
    @Attribute(.unique) var uid: UUID
    var name: String
    var order: Int
    var createdAt: Date
    var program: Program?
    @Relationship(deleteRule: .cascade, inverse: \TemplateItem.day) var items: [TemplateItem] = []

    init(uid: UUID = UUID(), name: String, order: Int = 0, createdAt: Date = .now) {
        self.uid = uid
        self.name = name
        self.order = order
        self.createdAt = createdAt
    }
}

extension ProgramDay {
    var orderedItems: [TemplateItem] { items.sorted { $0.order < $1.order } }
}

@Model
final class TemplateItem {
    @Attribute(.unique) var uid: UUID
    var order: Int
    var exerciseID: UUID
    var sets: Int
    var reps: Int
    var restSeconds: Int
    var supersetGroup: Int
    var day: ProgramDay?

    init(uid: UUID = UUID(), order: Int, exerciseID: UUID, sets: Int = 3, reps: Int = 10, restSeconds: Int = 120, supersetGroup: Int = 0) {
        self.uid = uid
        self.order = order
        self.exerciseID = exerciseID
        self.sets = sets
        self.reps = reps
        self.restSeconds = restSeconds
        self.supersetGroup = supersetGroup
    }
}

@Model
final class Workout {
    @Attribute(.unique) var uid: UUID
    var name: String
    var startedAt: Date
    var endedAt: Date?
    var notes: String
    var programDayID: UUID?
    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout) var exercises: [WorkoutExercise] = []

    init(uid: UUID = UUID(), name: String, startedAt: Date = .now, endedAt: Date? = nil, notes: String = "", programDayID: UUID? = nil) {
        self.uid = uid
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.notes = notes
        self.programDayID = programDayID
    }
}

extension Workout {
    var orderedExercises: [WorkoutExercise] { exercises.sorted { $0.order < $1.order } }
    var isFinished: Bool { endedAt != nil }
    var tonnage: Double { exercises.reduce(0) { $0 + $1.tonnage } }
    var completedSets: Int { exercises.reduce(0) { $0 + $1.sets.filter(\.isCompleted).count } }
    var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
}

@Model
final class WorkoutExercise {
    @Attribute(.unique) var uid: UUID
    var order: Int
    var exerciseID: UUID
    var nameSnapshot: String
    var note: String
    var supersetGroup: Int
    var restSeconds: Int
    var workout: Workout?
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.exercise) var sets: [SetEntry] = []

    init(uid: UUID = UUID(), order: Int, exerciseID: UUID, nameSnapshot: String, note: String = "", supersetGroup: Int = 0, restSeconds: Int = 120) {
        self.uid = uid
        self.order = order
        self.exerciseID = exerciseID
        self.nameSnapshot = nameSnapshot
        self.note = note
        self.supersetGroup = supersetGroup
        self.restSeconds = restSeconds
    }
}

extension WorkoutExercise {
    var orderedSets: [SetEntry] { sets.sorted { $0.order < $1.order } }
    var tonnage: Double {
        sets.reduce(0) { $0 + ($1.isCompleted && $1.kind.isWorking ? $1.weight * Double($1.reps) : 0) }
    }
}

@Model
final class SetEntry {
    @Attribute(.unique) var uid: UUID
    var order: Int
    /// Килограммы независимо от единиц интерфейса.
    var weight: Double
    var reps: Int
    var kindRaw: String
    var rpe: Double?
    var isCompleted: Bool
    var completedAt: Date?
    var exercise: WorkoutExercise?

    init(uid: UUID = UUID(), order: Int, weight: Double = 0, reps: Int = 0, kind: SetKind = .normal, rpe: Double? = nil, isCompleted: Bool = false, completedAt: Date? = nil) {
        self.uid = uid
        self.order = order
        self.weight = weight
        self.reps = reps
        self.kindRaw = kind.rawValue
        self.rpe = rpe
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }
}

extension SetEntry {
    var kind: SetKind {
        get { SetKind(rawValue: kindRaw) ?? .normal }
        set { kindRaw = newValue.rawValue }
    }
}

@Model
final class BodyEntry {
    @Attribute(.unique) var uid: UUID
    var date: Date
    var weight: Double
    var note: String

    init(uid: UUID = UUID(), date: Date = .now, weight: Double, note: String = "") {
        self.uid = uid
        self.date = date
        self.weight = weight
        self.note = note
    }
}

@Model
final class MeasureEntry {
    @Attribute(.unique) var uid: UUID
    var date: Date
    var kindRaw: String
    var value: Double

    init(uid: UUID = UUID(), date: Date = .now, kind: MeasureKind, value: Double) {
        self.uid = uid
        self.date = date
        self.kindRaw = kind.rawValue
        self.value = value
    }
}

extension MeasureEntry {
    var kind: MeasureKind { MeasureKind(rawValue: kindRaw) ?? .waist }
}

enum DuneSchema {
    static let models: [any PersistentModel.Type] = [
        Exercise.self, Program.self, ProgramDay.self, TemplateItem.self,
        Workout.self, WorkoutExercise.self, SetEntry.self, BodyEntry.self, MeasureEntry.self
    ]
}
