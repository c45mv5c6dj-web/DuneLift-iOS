import SwiftUI

/// Небольшая сцена для пустых экранов: солнце, дюны и предмет по смыслу.
struct EmptyStateIllustration: View {
    enum Kind { case workouts, history, chart, body, search }
    let kind: Kind
    @Environment(\.duneAccent) private var accent

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let sun = CGRect(x: w * 0.60, y: h * 0.10, width: h * 0.40, height: h * 0.40)
            ctx.fill(Path(ellipseIn: sun), with: .color(accent.opacity(0.85)))
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(DuneShape([(0, 0.62), (0.3, 0.50), (0.66, 0.66), (1, 0.52)]).path(in: rect), with: .color(Theme.borderSubtle))
            draw(kind, in: &ctx, size: size)
            ctx.fill(DuneShape([(0, 0.84), (0.36, 0.78), (0.74, 0.88), (1, 0.76)]).path(in: rect), with: .color(Theme.bgSecondary))
        }
        .frame(width: 210, height: 130)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityHidden(true)
    }

    private func draw(_ kind: Kind, in ctx: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let ink = GraphicsContext.Shading.color(Theme.textPrimary)
        func bar(_ x: CGFloat, _ y: CGFloat, _ bw: CGFloat, _ bh: CGFloat, _ r: CGFloat) {
            ctx.fill(Path(roundedRect: CGRect(x: x * w, y: y * h, width: bw * w, height: bh * h), cornerRadius: r), with: ink)
        }
        switch kind {
        case .workouts:
            bar(0.16, 0.575, 0.50, 0.035, 2)
            for x in [0.22, 0.555] as [CGFloat] { bar(x, 0.42, 0.045, 0.35, 4) }
            for x in [0.185, 0.602] as [CGFloat] { bar(x, 0.48, 0.028, 0.23, 3) }
        case .history:
            ctx.stroke(Path(roundedRect: CGRect(x: w * 0.24, y: h * 0.30, width: w * 0.30, height: h * 0.48), cornerRadius: 8), with: ink, lineWidth: 3)
            for r in 0..<3 {
                for c in 0..<3 { bar(0.285 + 0.08 * CGFloat(c), 0.46 + 0.09 * CGFloat(r), 0.03, 0.045, 2) }
            }
            bar(0.25, 0.38, 0.28, 0.02, 1)
        case .chart:
            for (i, v) in [0.18, 0.28, 0.24, 0.40].enumerated() { bar(0.20 + 0.10 * CGFloat(i), 0.80 - v, 0.06, v, 4) }
        case .body:
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.345, y: h * 0.18, width: h * 0.15, height: h * 0.15)), with: ink)
            bar(0.32, 0.36, 0.14, 0.46, 12)
            bar(0.27, 0.38, 0.035, 0.32, 4)
            bar(0.475, 0.38, 0.035, 0.32, 4)
        case .search:
            ctx.stroke(Path(ellipseIn: CGRect(x: w * 0.27, y: h * 0.28, width: h * 0.34, height: h * 0.34)), with: ink, lineWidth: 5)
            var handle = Path()
            handle.move(to: CGPoint(x: w * 0.46, y: h * 0.57))
            handle.addLine(to: CGPoint(x: w * 0.54, y: h * 0.72))
            ctx.stroke(handle, with: ink, style: StrokeStyle(lineWidth: 6, lineCap: .round))
        }
    }
}

struct EmptyState<Actions: View>: View {
    let kind: EmptyStateIllustration.Kind
    let title: String
    let message: String
    @ViewBuilder var actions: Actions
    var body: some View {
        VStack(spacing: 14) {
            EmptyStateIllustration(kind: kind)
            VStack(spacing: 6) {
                Text(title).font(.serif(.title3)).foregroundStyle(Theme.textPrimary)
                Text(message).font(.subheadline).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
            }
            actions
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }
}

extension EmptyState where Actions == EmptyView {
    init(kind: EmptyStateIllustration.Kind, title: String, message: String) {
        self.init(kind: kind, title: title, message: message) { EmptyView() }
    }
}
