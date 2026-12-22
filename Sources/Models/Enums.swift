import SwiftUI

enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case chest, back, shoulders, arms, legs, core
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chest: return "Грудь"
        case .back: return "Спина"
        case .shoulders: return "Плечи"
        case .arms: return "Руки"
        case .legs: return "Ноги"
        case .core: return "Кор"
        }
    }
    var color: Color {
        switch self {
        case .chest: return Theme.series[0]
        case .back: return Theme.series[2]
        case .shoulders: return Theme.series[3]
        case .arms: return Theme.series[5]
        case .legs: return Theme.series[1]
        case .core: return Theme.series[4]
        }
    }
}

enum Muscle: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest, delts, biceps, triceps, forearms, abs, lats, upperBack, lowerBack, glutes, quads, hamstrings, calves
    var id: String { rawValue }

    var title: String {
        switch self {
        case .chest: return "Грудь"
        case .delts: return "Дельты"
        case .biceps: return "Бицепс"
        case .triceps: return "Трицепс"
        case .forearms: return "Предплечья"
        case .abs: return "Пресс"
        case .lats: return "Широчайшие"
        case .upperBack: return "Верх спины"
        case .lowerBack: return "Поясница"
        case .glutes: return "Ягодицы"
        case .quads: return "Квадрицепсы"
        case .hamstrings: return "Бицепс бедра"
        case .calves: return "Икры"
        }
    }

    var group: MuscleGroup {
        switch self {
        case .chest: return .chest
        case .delts: return .shoulders
        case .biceps, .triceps, .forearms: return .arms
        case .abs, .lowerBack: return .core
        case .lats, .upperBack: return .back
        case .glutes, .quads, .hamstrings, .calves: return .legs
        }
    }

    /// Рабочих подходов в неделю по умолчанию.
    var defaultWeeklyGoal: Int {
        switch self {
        case .chest, .lats, .quads: return 12
        case .delts, .upperBack, .hamstrings: return 10
        case .biceps, .triceps, .glutes, .calves: return 8
        case .abs: return 8
        case .forearms, .lowerBack: return 4
        }
    }
}

enum Equipment: String, Codable, CaseIterable, Identifiable {
    case barbell, dumbbell, machine, cable, bodyweight, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .barbell: return "Штанга"
        case .dumbbell: return "Гантели"
        case .machine: return "Тренажёр"
        case .cable: return "Блок"
        case .bodyweight: return "Свой вес"
        case .other: return "Другое"
        }
    }
    var symbol: String {
        switch self {
        case .barbell: return "figure.strengthtraining.traditional"
        case .dumbbell: return "dumbbell"
        case .machine: return "gearshape"
        case .cable: return "point.topleft.down.to.point.bottomright.curvepath"
        case .bodyweight: return "figure.core.training"
        case .other: return "circle.grid.2x2"
        }
    }
}

enum Tracking: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Вес и повторы; свой вес с отягощением; время в секундах.
    case weighted, bodyweight, timed
    var id: String { rawValue }
    var title: String {
        switch self {
        case .weighted: return "Вес и повторы"
        case .bodyweight: return "Свой вес"
        case .timed: return "Время"
        }
    }
    var repsTitle: String { self == .timed ? "сек" : "повт" }
}

enum SetKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case warmup, normal, drop, failure
    var id: String { rawValue }
    var title: String {
        switch self {
        case .warmup: return "Разминочный"
        case .normal: return "Рабочий"
        case .drop: return "Дроп-сет"
        case .failure: return "До отказа"
        }
    }
    var letter: String {
        switch self {
        case .warmup: return "W"
        case .normal: return ""
        case .drop: return "D"
        case .failure: return "F"
        }
    }
    var color: Color {
        switch self {
        case .warmup: return Theme.series[3]
        case .normal: return Theme.textPrimary
        case .drop: return Theme.series[2]
        case .failure: return Theme.series[4]
        }
    }
    var isWorking: Bool { self != .warmup }
}

enum PRKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case oneRM, maxWeight, volume, reps
    var id: String { rawValue }
    var title: String {
        switch self {
        case .oneRM: return "1ПМ"
        case .maxWeight: return "Макс. вес"
        case .volume: return "Объём подхода"
        case .reps: return "Повторы"
        }
    }
    /// Внутри фразы: аббревиатура остаётся заглавной.
    var inline: String { self == .oneRM ? title : title.lowercased() }
}

enum OneRMFormula: String, Codable, CaseIterable, Identifiable, Sendable {
    case epley, brzycki
    var id: String { rawValue }
    var title: String { self == .epley ? "Эпли" : "Бжицки" }

    func estimate(weight: Double, reps: Int) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        if reps == 1 { return weight }
        let r = Double(min(reps, 30))
        switch self {
        case .epley: return weight * (1 + r / 30)
        case .brzycki: return weight * 36 / (37 - r)
        }
    }
}

enum EffortMode: String, Codable, CaseIterable, Identifiable {
    case off, rpe, rir
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: return "Не вести"
        case .rpe: return "RPE"
        case .rir: return "RIR"
        }
    }
    /// В базе хранится RPE; RIR = 10 − RPE.
    var options: [Double] {
        switch self {
        case .off: return []
        case .rpe: return [6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10]
        case .rir: return [10, 9, 8, 7, 6, 5]
        }
    }
    func label(_ rpe: Double) -> String {
        self == .rir ? Fmt.num(10 - rpe, 1) : Fmt.num(rpe, 1)
    }
}

enum MeasureKind: String, Codable, CaseIterable, Identifiable {
    case chest, waist, shoulders, biceps, thighs, calves, bodyFat
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chest: return "Грудь"
        case .waist: return "Талия"
        case .shoulders: return "Плечи"
        case .biceps: return "Бицепсы"
        case .thighs: return "Бёдра"
        case .calves: return "Икры"
        case .bodyFat: return "Жир"
        }
    }
    var unit: String { self == .bodyFat ? "%" : "см" }
    var color: Color {
        switch self {
        case .chest: return Theme.series[0]
        case .waist: return Theme.series[1]
        case .shoulders: return Theme.series[2]
        case .biceps: return Theme.series[3]
        case .thighs: return Theme.series[4]
        case .calves: return Theme.series[5]
        case .bodyFat: return Theme.textSecondary
        }
    }
}

enum DashboardCard: String, Codable, CaseIterable, Identifiable {
    case bodyWeight, weekly, muscles, records, calendar
    var id: String { rawValue }
    var title: String {
        switch self {
        case .bodyWeight: return "Вес тела"
        case .weekly: return "Недельный прогресс"
        case .muscles: return "Карта мышц"
        case .records: return "Последние рекорды"
        case .calendar: return "Календарь месяца"
        }
    }
    var symbol: String {
        switch self {
        case .bodyWeight: return "scalemass"
        case .weekly: return "chart.bar"
        case .muscles: return "figure.arms.open"
        case .records: return "trophy"
        case .calendar: return "calendar"
        }
    }
}
