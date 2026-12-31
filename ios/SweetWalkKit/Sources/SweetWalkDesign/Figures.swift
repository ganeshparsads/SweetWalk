#if canImport(SwiftUI)
import SweetWalkCore
import SwiftUI

/// A walk's minutes on its picture, one ray each, doing what the thing does: steam over dumplings, the sun going down behind the letters, grass.
///
/// They stand on the bottom edge, or hang from the top one. The long and the short ones come from the number of minutes alone, so the same walk always looks the same. The sun and the burst go on past both sides by `out`.
public struct FigureShape: Shape {
    var figure: Poster.Figure, minutes: Int, out: CGFloat
    public init(_ figure: Poster.Figure, minutes: Int, out: CGFloat = 0) { self.figure = figure; self.minutes = max(1, minutes); self.out = out }

    public func path(in rect: CGRect) -> Path {
        guard rect.width > 1, rect.height > 1 else { return Path() }
        return Path { p in
            switch figure {
            case .steam: steam(&p, rect); case .drips: drips(&p, rect); case .sound: sound(&p, rect); case .sun: sun(&p, rect); case .grass: grass(&p, rect)
            case .waves: waves(&p, rect); case .books: books(&p, rect); case .record: record(&p, rect); case .rain: rain(&p, rect); case .burst: burst(&p, rect)
            }
        }
    }

    // MARK: What they share

    /// Somewhere between 0 and 1, and always the same for the same ray of the same walk.
    private func any(_ i: Int, _ more: Int = 0) -> Double { let v = sin(Double(i) * 127.1 + Double(minutes + more) * 311.7) * 43758.5453; return v - v.rounded(.down) }
    private func step(_ r: CGRect) -> Double { r.width / max(1, Double(minutes) - 0.42) }
    /// Where each one stands, from edge to edge, when it reaches this far to both sides.
    private func places(_ r: CGRect, _ half: Double) -> [Double] { (0..<minutes).map { minutes > 1 ? r.minX + half + (r.width - 2 * half) * Double($0) / Double(minutes - 1) : r.midX } }
    /// A ray that isn't straight, with round ends. `at` is its middle from one end to the other, and `half` is half its width there.
    private func ribbon(_ p: inout Path, _ half: (Double) -> Double, _ at: (Double) -> CGPoint) {
        let steps = 36
        /// Which way it's going there.
        func way(_ t: Double) -> Double { let a = at(max(0, t - 0.004)), b = at(min(1, t + 0.004)); return atan2(b.y - a.y, b.x - a.x) }
        func off(_ t: Double, _ turn: Double) -> CGPoint { let c = at(t), h = half(t), to = way(t) + turn; return CGPoint(x: c.x + h * cos(to), y: c.y + h * sin(to)) }
        var edge = (0...steps).map { off(Double($0) / Double(steps), -.pi / 2) }
        edge += (1..<8).map { off(1, -.pi / 2 + .pi * Double($0) / 8) }
        edge += (0...steps).reversed().map { off(Double($0) / Double(steps), .pi / 2) }
        edge += (1..<8).map { off(0, .pi / 2 + .pi * Double($0) / 8) }
        p.addLines(edge); p.closeSubpath()
    }

    // MARK: Each of them

    /// They rise off the letters side by side, all in the same slow wave.
    private func steam(_ p: inout Path, _ r: CGRect) {
        let thick = min(step(r) * 0.27, 17), sway = min(step(r) * 0.36, 20), wave = min(300, r.height * 0.8)
        for (i, x) in places(r, thick + sway).enumerated() {
            let side = abs((Double(i) + 0.5) / Double(minutes) * 2 - 1), long = (r.height - 2 * thick) * (1 - 0.28 * side * side) * (i % 2 == 1 ? 0.6 : 1) * (0.88 + 0.12 * any(i))
            ribbon(&p, { thick * (0.6 + 0.4 * min(1, $0 * 1.6)) }) { t in CGPoint(x: x - sway * sin(t * long / wave * 2 * .pi), y: r.maxY - thick - long * t) }
        }
    }
    /// What melts runs down from them.
    private func drips(_ p: inout Path, _ r: CGRect) {
        let half = min(step(r) * 0.3, 24)
        for (i, x) in places(r, half).enumerated() {
            let long = (r.height - half) * (i % 2 == 1 ? 0.16 + 0.34 * any(i) : 0.5 + 0.5 * any(i))
            ribbon(&p, { half * (0.62 + 0.38 * $0 * $0) }) { t in CGPoint(x: x, y: r.minY + long * t) }
        }
    }
    /// A bar each, as loud as the band.
    private func sound(_ p: inout Path, _ r: CGRect) {
        let half = min(step(r) * 0.31, 44)
        for (i, x) in places(r, half).enumerated() {
            let beat = abs(sin(Double(i) * 0.83 + 0.5) * cos(Double(i) * 0.31 + 0.2)), long = max(half * 2, r.height * (0.14 + 0.86 * min(1, 0.25 * any(i) + beat)))
            p.addRoundedRect(in: CGRect(x: x - half, y: r.maxY - long, width: half * 2, height: long), cornerSize: CGSize(width: half, height: half))
        }
    }
    /// Half of it is behind the letters.
    private func sun(_ p: inout Path, _ r: CGRect) {
        let round = min(r.height * 0.4, 250), near = round * 1.16, thick = min(9, near * .pi / Double(minutes) * 0.26)
        p.addArc(center: CGPoint(x: r.midX, y: r.maxY), radius: round, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); p.closeSubpath()
        for i in 0..<minutes {
            let a = (-0.5 + (Double(i) + 0.5) / Double(minutes)) * .pi, edge = min(r.height / max(0.01, cos(a)), (r.width / 2 + out - 14) / max(0.01, abs(sin(a)))), far = near + (edge - near) * (i % 2 == 1 ? 0.62 : 1)
            p.addRay(Burst.Ray(x: r.midX + sin(a) * near, y: r.maxY - cos(a) * near, angle: a, length: max(0, far - near), narrow: thick * 0.7, wide: thick * 1.7, soft: thick * 0.6))
        }
    }
    /// Blades, each with a lean of its own.
    private func grass(_ p: inout Path, _ r: CGRect) {
        let wide = min(step(r) * 0.42, 26)
        for (i, x) in places(r, wide + 20).enumerated() {
            let long = r.height * (0.6 + 0.4 * any(i)) * (i % 2 == 1 ? 0.6 : 1), lean = (any(i, 3) - 0.5) * long * 0.42, y = r.maxY
            p.move(to: CGPoint(x: x - wide, y: y))
            p.addQuadCurve(to: CGPoint(x: x + lean, y: y - long), control: CGPoint(x: x - wide * 0.7 + lean * 0.2, y: y - long * 0.6))
            p.addQuadCurve(to: CGPoint(x: x + wide, y: y), control: CGPoint(x: x + wide * 0.9 + lean * 0.2, y: y - long * 0.55)); p.closeSubpath()
        }
    }
    /// Short ones in rows, moved over from row to row.
    private func waves(_ p: inout Path, _ r: CGRect) {
        let rows = max(2, Int((Double(minutes) / 2.2).squareRoot().rounded())), each = Int((Double(minutes) / Double(rows)).rounded(.up)), wide = r.width / Double(each)
        for i in 0..<minutes {
            let row = i / each, x = r.minX + wide * (Double(i % each) + (row % 2 == 1 ? 0.25 : 0)), y = r.minY + 40 + (r.height - 60) * Double(row) / Double(rows - 1)
            ribbon(&p, { min(13, wide * 0.07) * (0.75 + 0.5 * sin($0 * .pi)) }) { t in CGPoint(x: x + wide * 0.68 * t, y: y + sin(t * 2 * .pi) * min(18, wide * 0.09)) }
        }
    }
    /// On a shelf, and the last one leans.
    private func books(_ p: inout Path, _ r: CGRect) {
        func high(_ i: Int) -> Double { r.height * (0.46 + 0.44 * any(i, 9)) }
        let lean = minutes > 1 ? 9 * Double.pi / 180 : 0, over = high(minutes - 1) * sin(lean), weights = (0..<minutes).map { 0.75 + 0.7 * any($0) }
        let gap = min(9, r.width / Double(minutes) * 0.16), unit = min(74, (r.width - over - 8 - gap * Double(minutes)) / weights.reduce(0, +))
        var x = r.minX
        for i in 0..<minutes {
            let wide = weights[i] * unit, tall = high(i), isLast = i == minutes - 1
            var book = Path(roundedRect: CGRect(x: 0, y: -tall, width: wide, height: tall), cornerRadius: min(10, wide * 0.3))
            // The bands on its back, where it's wide enough to have any.
            if wide > 16 {
                let b = any(i, 5), band = max(6, tall * 0.022)
                for down in b > 0.4 ? [0.82, 0.72] : [0.82] { book.addRect(CGRect(x: 0, y: -tall * (down + 0.06 * b), width: wide, height: band)) }
            }
            p.addPath(book, transform: CGAffineTransform(translationX: isLast ? x + over + 4 : x, y: r.maxY).rotated(by: isLast ? -lean : 0))
            x += wide + gap
        }
    }
    /// A mark for each round its label.
    private func record(_ p: inout Path, _ r: CGRect) {
        let half = min(r.height * 0.5, 330), middle = CGPoint(x: r.midX, y: r.maxY - half)
        func circle(_ share: Double) -> CGRect { CGRect(x: middle.x - half * share, y: middle.y - half * share, width: half * share * 2, height: half * share * 2) }
        p.addEllipse(in: circle(1)); p.addPath(RingShape(minutes: minutes, inner: 0.56).path(in: circle(0.93))); p.addEllipse(in: circle(0.36)); p.addEllipse(in: circle(0.05))
    }
    /// It comes down on them at a slant.
    private func rain(_ p: inout Path, _ r: CGRect) {
        let rows = max(1, min(4, Int((Double(minutes) / 2.4).squareRoot().rounded()))), tall = r.height / Double(rows)
        var i = 0
        for row in 0..<rows {
            let here = minutes / rows + (row < minutes % rows ? 1 : 0), wide = r.width / Double(max(1, here))
            for c in 0..<here {
                let long = tall * (0.6 + 0.2 * any(i)), x = r.minX + wide * (Double(c) + 0.5 + (row % 2 == 1 ? 0.22 : -0.22)) + long * 0.14, top = r.minY + tall * Double(row) + tall * 0.16 * any(i, 2)
                ribbon(&p, { min(15, wide * 0.13) * (0.3 + 0.7 * $0) }) { t in CGPoint(x: x - long * 0.28 * t, y: top + long * t) }
                i += 1
            }
        }
    }
    /// The upper half of the app's own, out from behind the letters.
    private func burst(_ p: inout Path, _ r: CGRect) {
        let n = Double(minutes), clear = min(260, r.height * 0.7), spread = atan((r.width / 2 + out - 40) / clear) * (n < 6 ? 0.7 : 0.97)
        for i in 0..<minutes {
            let a = n > 1 ? -spread + 2 * spread * Double(i) / (n - 1) : 0, near = clear / cos(a), apart = near * 2 * spread / max(1, n - 1), edge = min((r.height + clear) / cos(a), (r.width / 2 + out - 14) / max(1e-6, abs(sin(a))))
            let far = max(near + 34, near + (edge - near) * (i % 2 == 1 ? 0.62 : 1)), thin = min(8, apart * 0.22), wide = min(min(thin + (far - near) * 0.034, apart * far / near * 0.3), 24)
            p.addRay(Burst.Ray(x: r.midX + sin(a) * near, y: r.maxY + clear - cos(a) * near, angle: a, length: far - near, narrow: thin, wide: wide, soft: thin * 0.6))
        }
    }
}

extension Poster.Figure {
    /// It hangs under the letters. The others stand on them.
    public var hangs: Bool { self == .drips || self == .waves }
    /// What lies on something else is cut out of it: the bands on a book, and the marks and the label of a record.
    public var fill: FillStyle { FillStyle(eoFill: self == .books || self == .record) }
}
#endif
