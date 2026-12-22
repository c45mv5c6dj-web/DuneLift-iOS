import SwiftUI

extension Path {
    /// Замкнутый или открытый сплайн Катмулла — Рома через точки.
    static func spline(_ p: [CGPoint], closed: Bool, tension: CGFloat = 0.5) -> Path {
        var path = Path()
        guard p.count > 2 else { return path }
        let n = p.count
        func at(_ i: Int) -> CGPoint { closed ? p[(i % n + n) % n] : p[min(max(i, 0), n - 1)] }
        path.move(to: p[0])
        let k = tension / 3
        for i in 0..<(closed ? n : n - 1) {
            let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
            path.addCurve(
                to: c,
                control1: CGPoint(x: b.x + (c.x - a.x) * k, y: b.y + (c.y - a.y) * k),
                control2: CGPoint(x: c.x - (d.x - b.x) * k, y: c.y - (d.y - b.y) * k)
            )
        }
        if closed { path.closeSubpath() }
        return path
    }
}

/// Гребень дюны: опорные точки в долях ширины и высоты, низ закрыт.
struct DuneShape: Shape {
    let points: [CGPoint]

    init(_ raw: [(CGFloat, CGFloat)]) { points = raw.map { CGPoint(x: $0.0, y: $0.1) } }

    func path(in r: CGRect) -> Path {
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        func map(_ p: CGPoint) -> CGPoint { CGPoint(x: r.minX + p.x * r.width, y: r.minY + p.y * r.height) }
        path.move(to: map(first))
        for (a, b) in zip(points, points.dropFirst()) {
            let mid = (a.x + b.x) / 2
            path.addCurve(to: map(b), control1: map(CGPoint(x: mid, y: a.y)), control2: map(CGPoint(x: mid, y: b.y)))
        }
        path.addLine(to: CGPoint(x: map(last).x, y: r.maxY))
        path.addLine(to: CGPoint(x: map(first).x, y: r.maxY))
        path.closeSubpath()
        return path
    }
}
