import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    /// Динамический цвет: светлое и тёмное значение.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum Theme {
    static let bgPrimary = Color(light: 0xF5EFE6, dark: 0x120E0C)
    static let bgSurface = Color(light: 0xFCF9F4, dark: 0x1E1814)
    static let bgSecondary = Color(light: 0xE8DECF, dark: 0x2B221D)
    static let borderSubtle = Color(light: 0xD9CBB8, dark: 0x3E3129)
    static let textPrimary = Color(light: 0x1D1713, dark: 0xF6EFE7)
    static let textSecondary = Color(light: 0x5F5044, dark: 0xB3A090)
    static let textTertiary = Color(light: 0x8D7C6E, dark: 0x7C6A5D)
    /// Текст и глифы поверх акцентной заливки.
    static let onAccent = Color(light: 0xFCF9F4, dark: 0x1D1713)
    static let danger = Color(light: 0xA8402F, dark: 0xD9735F)

    static let series: [Color] = [
        Color(hex: 0xD45B32), Color(hex: 0x5A825B), Color(hex: 0x537796),
        Color(hex: 0xC28C3A), Color(hex: 0xA65C52), Color(hex: 0x7E607A)
    ]

    static let radius: CGFloat = 20
    static let innerRadius: CGFloat = 12
    static let gutter: CGFloat = 16
}

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AccentChoice: String, Codable, CaseIterable, Identifiable {
    case terracotta, sage, ocean, ochre
    var id: String { rawValue }
    var title: String {
        switch self {
        case .terracotta: return "Терракота"
        case .sage: return "Шалфей"
        case .ocean: return "Океан"
        case .ochre: return "Охра"
        }
    }
    var color: Color {
        switch self {
        case .terracotta: return Color(light: 0xD45B32, dark: 0xEB754B)
        case .sage: return Color(light: 0x4F7550, dark: 0x76A377)
        case .ocean: return Color(light: 0x476985, dark: 0x7398B8)
        case .ochre: return Color(light: 0xB37E2E, dark: 0xD49E48)
        }
    }
}

private struct DuneAccentKey: EnvironmentKey {
    static let defaultValue: Color = AccentChoice.terracotta.color
}

extension EnvironmentValues {
    var duneAccent: Color {
        get { self[DuneAccentKey.self] }
        set { self[DuneAccentKey.self] = newValue }
    }
}

// MARK: - Типографика

extension Font {
    /// New York для заголовков, дат и рекордов.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif, weight: weight)
    }
    static func serif(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

// MARK: - Карточка

struct DuneCardModifier: ViewModifier {
    var padding: CGFloat
    var fill: Color
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                            .strokeBorder(Theme.borderSubtle, lineWidth: 1)
                    )
            )
    }
}

extension View {
    func duneCard(padding: CGFloat = 16, fill: Color = Theme.bgSurface) -> some View {
        modifier(DuneCardModifier(padding: padding, fill: fill))
    }

    func duneScreen() -> some View {
        background(Theme.bgPrimary.ignoresSafeArea())
    }

    /// Единый вид системных List и Form. Стиль, заданный на самом List, важнее.
    func duneForm() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bgPrimary.ignoresSafeArea())
    }
}
