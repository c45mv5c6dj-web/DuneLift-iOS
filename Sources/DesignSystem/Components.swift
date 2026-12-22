import SwiftUI

// MARK: - Кнопки

struct DunePrimaryButton: ButtonStyle {
    @Environment(\.duneAccent) private var accent
    @Environment(\.isEnabled) private var enabled
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .headline)
            .foregroundStyle(enabled ? Theme.onAccent : Theme.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, compact ? 14 : 18)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 38 : 50)
            .background(enabled ? accent : Theme.bgSecondary, in: RoundedRectangle(cornerRadius: compact ? 12 : 15, style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct DuneSecondaryButton: ButtonStyle {
    var compact = false
    var tint: Color = Theme.textPrimary
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.medium) : .headline.weight(.medium))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, compact ? 12 : 16)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 38 : 50)
            .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: compact ? 12 : 15, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

/// Карточка-кнопка: лёгкое нажатие без системного подсвечивания.
struct DuneRowButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.65 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

struct RoundIconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 36
    var filled = false
    let action: () -> Void
    @Environment(\.duneAccent) private var accent
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(filled ? Theme.onAccent : Theme.textPrimary)
                .frame(width: size, height: size)
                .background(filled ? accent : Theme.bgSecondary, in: Circle())
                .contentShape(Circle().inset(by: -6))
        }
        .buttonStyle(DuneRowButton())
        .accessibilityLabel(label)
    }
}

// MARK: - Чипы и переключатели

struct Chip: View {
    let title: String
    var symbol: String?
    var isOn: Bool
    let action: () -> Void
    @Environment(\.duneAccent) private var accent
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.caption.weight(.medium)) }
                Text(title).font(.subheadline.weight(.medium)).lineLimit(1)
            }
            .foregroundStyle(isOn ? Theme.onAccent : Theme.textSecondary)
            .padding(.horizontal, 13)
            .frame(height: 34)
            .background(isOn ? accent : Theme.bgSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : Theme.borderSubtle, lineWidth: 1))
            .fixedSize()
        }
        .buttonStyle(DuneRowButton())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Сегментированный переключатель в стиле приложения.
struct DuneSegments<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var selection: T
    @Namespace private var space
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { value, title in
                let on = value == selection
                Button {
                    withAnimation(.snappy(duration: 0.28)) { selection = value }
                } label: {
                    Text(title)
                        .font(.subheadline.weight(on ? .semibold : .medium))
                        .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Theme.bgSurface)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.borderSubtle, lineWidth: 1))
                                    .matchedGeometryEffect(id: "seg", in: space)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Заголовки и показатели

struct CardHeader<Trailing: View>: View {
    let title: String
    var symbol: String?
    @ViewBuilder var trailing: Trailing
    @Environment(\.duneAccent) private var accent
    var body: some View {
        HStack(spacing: 8) {
            if let symbol {
                Image(systemName: symbol)
                    .symbolRenderingMode(.hierarchical)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(accent)
                    .frame(width: 20)
            }
            Text(title).font(.serif(.headline)).foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 8)
            trailing.buttonStyle(.borderless)
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(title: String, symbol: String? = nil) {
        self.init(title: title, symbol: symbol) { EmptyView() }
    }
}

struct SectionTitle: View {
    let title: String
    var detail: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.serif(.title3)).foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 8)
            if let detail { Text(detail).font(.footnote).monospacedDigit().foregroundStyle(Theme.textSecondary) }
        }
        .padding(.top, 6)
    }
}

struct Metric: View {
    let title: String
    let value: String
    var detail: String?
    var detailColor: Color = Theme.textSecondary
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.65)
            if let detail {
                Text(detail).font(.caption).monospacedDigit().foregroundStyle(detailColor).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct PRBadge: View {
    let kinds: [PRKind]
    @Environment(\.duneAccent) private var accent
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "trophy.fill").font(.caption2)
            Text(kinds.first?.title ?? "Рекорд").font(.caption2.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(accent)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(accent.opacity(0.14), in: Capsule())
        .accessibilityLabel("Рекорд: " + kinds.map(\.title).joined(separator: ", "))
    }
}

// MARK: - Мини-графики

struct Sparkline: View {
    let values: [Double]
    var color: Color
    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1, let lo = values.min(), let hi = values.max() else { return }
            let span = max(hi - lo, 0.0001)
            let inset: CGFloat = 4
            let w = size.width - inset * 2, h = size.height - inset * 2
            let pts = values.enumerated().map { i, v in
                CGPoint(x: inset + w * CGFloat(i) / CGFloat(values.count - 1), y: inset + h * CGFloat(1 - (v - lo) / span))
            }
            var line = Path()
            line.addLines(pts)
            var area = line
            area.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: size.height))
            area.addLine(to: CGPoint(x: pts[0].x, y: size.height))
            area.closeSubpath()
            ctx.fill(area, with: .color(color.opacity(0.12)))
            ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            let end = pts[pts.count - 1]
            ctx.fill(Path(ellipseIn: CGRect(x: end.x - 3.5, y: end.y - 3.5, width: 7, height: 7)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

struct ProgressRing: View {
    let value: Double
    var lineWidth: CGFloat = 9
    @Environment(\.duneAccent) private var accent
    var body: some View {
        ZStack {
            Circle().stroke(Theme.bgSecondary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, value)))
                .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
    }
}

struct ProgressBar: View {
    let value: Double
    var color: Color
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.bgSecondary)
                Capsule().fill(color).frame(width: max(height, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Раскладка чипов

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let r = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? r.width, height: r.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = arrange(width: bounds.width, subviews: subviews)
        for (i, p) in r.points.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing
            widest = max(widest, x - spacing)
            row = max(row, s.height)
        }
        return (points, widest, y + row)
    }
}

// MARK: - Поля ввода

/// Числовое поле с запятой, пустое при нуле. Текст живёт локально и не перерисовывает таблицу.
struct DecimalField: View {
    let placeholder: String
    @Binding var value: Double
    var fraction = 2
    @State private var text = ""
    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(fraction == 0 ? .numberPad : .decimalPad)
            .monospacedDigit()
            .onAppear { text = value == 0 ? "" : Self.string(value, fraction) }
            .onChange(of: text) { _, new in
                let parsed = Fmt.parse(new) ?? 0
                if abs(parsed - value) > 0.0001 { value = parsed }
            }
            .onChange(of: value) { _, new in
                if abs((Fmt.parse(text) ?? 0) - new) > 0.005 { text = new == 0 ? "" : Self.string(new, fraction) }
            }
    }

    /// Без разделителей тысяч: иначе «1 250» не разобрать обратно.
    static func string(_ v: Double, _ fraction: Int) -> String {
        Fmt.num(v, fraction).filter { $0.isNumber || $0 == "," || $0 == "." }
    }
}

struct StepperRow: View {
    let title: String
    let value: String
    let onMinus: () -> Void
    let onPlus: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(title).foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 8)
            RoundIconButton(symbol: "minus", label: title + ": меньше", size: 32, action: onMinus)
            Text(value).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.7).frame(minWidth: 58)
            RoundIconButton(symbol: "plus", label: title + ": больше", size: 32, action: onPlus)
        }
    }
}

struct SearchField: View {
    let prompt: String
    @Binding var text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.textTertiary)
            TextField(prompt, text: $text)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.textTertiary) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Очистить поиск")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(Theme.bgSurface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Theme.borderSubtle, lineWidth: 1))
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.borderSubtle).frame(height: 1).opacity(0.7) }
}

extension View {
    /// Menu рисует собственную подпись без системной рамки.
    func duneMenu() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
    }
}
