import SwiftUI
import Observation

struct CardSetting: Codable, Equatable, Identifiable {
    var card: DashboardCard
    var isOn: Bool
    var id: String { card.rawValue }
}

struct SettingsData: Codable, Equatable {
    var theme: ThemeMode = .system
    var accent: AccentChoice = .terracotta
    var unit: WeightUnit = .kg
    var barWeight: Double = 20
    var stepSmall: Double = 2.5
    var stepBig: Double = 5
    /// Доступные блины в текущих единицах.
    var plates: [Double] = SettingsData.kgPlates
    var formula: OneRMFormula = .epley
    var effort: EffortMode = .off
    var defaultRest: Int = 120
    var autoRest: Bool = true
    var restNotifications: Bool = true
    var keepAwake: Bool = true
    var weeklyGoal: Int = 4
    var muscleGoals: [String: Int] = [:]
    var cards: [CardSetting] = DashboardCard.allCases.map { CardSetting(card: $0, isOn: true) }
    var measures: [MeasureKind] = [.chest, .waist, .biceps]
    var targetWeight: Double?

    static let kgPlates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]
    static let lbPlates: [Double] = [45, 35, 25, 10, 5, 2.5]
    static let kgAll: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25, 1, 0.5]
    static let lbAll: [Double] = [55, 45, 35, 25, 10, 5, 2.5, 1.25]

    func goal(for muscle: Muscle) -> Int { muscleGoals[muscle.rawValue] ?? muscle.defaultWeeklyGoal }

    init() {}

    /// Терпимое декодирование: новые поля не ломают старые бэкапы.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SettingsData()
        func get<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
        }
        theme = get(.theme, d.theme)
        accent = get(.accent, d.accent)
        unit = get(.unit, d.unit)
        barWeight = get(.barWeight, d.barWeight)
        stepSmall = get(.stepSmall, d.stepSmall)
        stepBig = get(.stepBig, d.stepBig)
        plates = get(.plates, d.plates)
        formula = get(.formula, d.formula)
        effort = get(.effort, d.effort)
        defaultRest = get(.defaultRest, d.defaultRest)
        autoRest = get(.autoRest, d.autoRest)
        restNotifications = get(.restNotifications, d.restNotifications)
        keepAwake = get(.keepAwake, d.keepAwake)
        weeklyGoal = max(1, get(.weeklyGoal, d.weeklyGoal))
        muscleGoals = get(.muscleGoals, d.muscleGoals)
        measures = get(.measures, d.measures)
        targetWeight = (try? c.decodeIfPresent(Double.self, forKey: .targetWeight)) ?? nil
        var stored = get(.cards, d.cards)
        for card in DashboardCard.allCases where !stored.contains(where: { $0.card == card }) {
            stored.append(CardSetting(card: card, isOn: true))
        }
        cards = stored
    }
}

@Observable
final class AppSettings {
    private static let key = "dunelift.settings.v1"

    var data: SettingsData {
        didSet { if data != oldValue { persist() } }
    }

    init() {
        if let raw = UserDefaults.standard.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(SettingsData.self, from: raw) {
            data = decoded
        } else {
            data = SettingsData()
        }
    }

    private func persist() {
        if let raw = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(raw, forKey: Self.key)
        }
    }

    var unit: WeightUnit { data.unit }
    var accent: Color { data.accent.color }

    /// Смена единиц подбирает привычные гриф, блины и шаги.
    func setUnit(_ unit: WeightUnit) {
        guard unit != data.unit else { return }
        var d = data
        d.unit = unit
        if unit == .lb {
            d.barWeight = 45; d.plates = SettingsData.lbPlates; d.stepSmall = 5; d.stepBig = 10
        } else {
            d.barWeight = 20; d.plates = SettingsData.kgPlates; d.stepSmall = 2.5; d.stepBig = 5
        }
        data = d
    }
}
