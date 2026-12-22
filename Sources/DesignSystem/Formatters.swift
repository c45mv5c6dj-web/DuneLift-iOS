import Foundation

extension Locale {
    static let dune = Locale(identifier: "ru_RU")
}

extension Calendar {
    static let dune: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = .dune
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }()

    func startOfWeek(_ date: Date) -> Date {
        dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(for: date)
    }

    func startOfMonth(_ date: Date) -> Date {
        dateInterval(of: .month, for: date)?.start ?? startOfDay(for: date)
    }

    func adding(days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date
    }
}

enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case kg, lb
    var id: String { rawValue }
    var title: String { self == .kg ? "кг" : "lb" }
    static let kgPerLb = 0.45359237
    func fromKg(_ kg: Double) -> Double { self == .kg ? kg : kg / Self.kgPerLb }
    func toKg(_ value: Double) -> Double { self == .kg ? value : value * Self.kgPerLb }
}

enum Fmt {
    private static func number(_ fraction: Int) -> NumberFormatter {
        let f = NumberFormatter()
        f.locale = .dune
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = fraction
        return f
    }

    private static func date(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = .dune
        f.calendar = .dune
        f.dateFormat = format
        return f
    }

    private static let n0 = number(0)
    private static let n1 = number(1)
    private static let n2 = number(2)

    private static let fullDayF = date("EEEE, d MMMM")
    private static let dayF = date("d MMMM")
    private static let dayYearF = date("d MMMM yyyy")
    private static let shortF = date("d MMM")
    private static let monthF = date("LLLL yyyy")
    private static let monthShortF = date("LLL")
    private static let weekdayF = date("EE")
    private static let timeF = date("HH:mm")
    private static let isoF = date("yyyy-MM-dd")
    private static let isoTimeF = date("yyyy-MM-dd HH:mm")

    static func num(_ v: Double, _ fraction: Int = 1) -> String {
        guard v.isFinite else { return "0" }
        let f = fraction == 0 ? n0 : (fraction == 1 ? n1 : n2)
        return f.string(from: NSNumber(value: v)) ?? "0"
    }

    static func signed(_ v: Double, _ fraction: Int = 1) -> String {
        let s = num(abs(v), fraction)
        if s == "0" { return "0" }
        return (v > 0 ? "+" : "−") + s
    }

    /// Вес без единицы, с точностью до сотых.
    static func weight(_ kg: Double, _ unit: WeightUnit) -> String { num(unit.fromKg(kg), 2) }
    static func weightU(_ kg: Double, _ unit: WeightUnit) -> String { weight(kg, unit) + " " + unit.title }
    static func weight1(_ kg: Double, _ unit: WeightUnit) -> String { num(unit.fromKg(kg), 1) + " " + unit.title }

    static func tonnage(_ kg: Double, _ unit: WeightUnit) -> String {
        let v = unit.fromKg(kg)
        if unit == .kg && v >= 10_000 { return num(v / 1000, 1) + " т" }
        return num(v, 0) + " " + unit.title
    }

    static func capitalized(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.uppercased() + s.dropFirst()
    }

    static func fullDay(_ d: Date) -> String { capitalized(fullDayF.string(from: d)) }
    static func day(_ d: Date) -> String { dayF.string(from: d) }
    static func dayYear(_ d: Date) -> String { dayYearF.string(from: d) }
    static func short(_ d: Date) -> String { shortF.string(from: d) }
    static func month(_ d: Date) -> String { capitalized(monthF.string(from: d)) }
    static func monthShort(_ d: Date) -> String { capitalized(monthShortF.string(from: d).replacingOccurrences(of: ".", with: "")) }
    static func weekday(_ d: Date) -> String { capitalized(weekdayF.string(from: d)) }
    static func time(_ d: Date) -> String { timeF.string(from: d) }
    static func iso(_ d: Date) -> String { isoF.string(from: d) }
    static func isoTime(_ d: Date) -> String { isoTimeF.string(from: d) }

    static func relativeDay(_ d: Date, now: Date = .now) -> String {
        let cal = Calendar.dune
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day ?? 0
        switch days {
        case 0: return "сегодня"
        case 1: return "вчера"
        case 2...6: return "\(days) \(plural(days, "день", "дня", "дней")) назад"
        default: return cal.component(.year, from: d) == cal.component(.year, from: now) ? day(d) : dayYear(d)
        }
    }

    static func clock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let h = s / 3600, m = s % 3600 / 60, r = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, r) : String(format: "%d:%02d", m, r)
    }

    static func duration(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        return m >= 60 ? "\(m / 60) ч \(m % 60) мин" : "\(m) мин"
    }

    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let a = abs(n) % 100, b = a % 10
        if (11...14).contains(a) { return many }
        if b == 1 { return one }
        if (2...4).contains(b) { return few }
        return many
    }

    static func count(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        "\(n) \(plural(n, one, few, many))"
    }

    static func parse(_ text: String) -> Double? {
        let t = text.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." }
        return t.isEmpty ? nil : Double(t)
    }
}
