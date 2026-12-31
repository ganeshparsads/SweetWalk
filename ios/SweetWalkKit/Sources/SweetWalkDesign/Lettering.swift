#if canImport(CoreText)
import CoreGraphics
import CoreText
import SweetWalkCore
import Foundation
import SwiftUI
import Synchronization
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Sets words the way a sign painter does: every line's letters are cut wider, narrower, taller or shorter
/// until the words fill the board. The price is the sign's full stop.
public struct Board {
    /// How the words break into lines, and whether the price ends the last line or gets a row of its own.
    public struct Plan: Hashable, Sendable {
        public var lines: [String]
        public var below: Bool
        /// Somebody has typed these. One short word by itself would fill the whole board, so its letters get no taller than those of two lines would be there, or than a longer word's are at that width.
        public var typed: Bool
        public init(lines: [String], below: Bool = false, typed: Bool = false) { self.lines = lines; self.below = below; self.typed = typed }
    }
    public struct Line {
        /// Letters with their baseline at y = 0 and the left edge at x = 0, y pointing down.
        public var path: CGPath
        public var baseline, height, width: CGFloat
    }

    public private(set) var lines: [Line] = []
    /// Where the price goes.
    public private(set) var price: CGRect = .zero
    public private(set) var height: CGFloat = 0
    /// How far the last line hangs below its baseline, as Spanish's upside-down marks do.
    public private(set) var tail: CGFloat = 0

    static let gap: CGFloat = 0.13   // between lines, as a share of the letter height
    /// Under a line with a tail, like a Q's, the tail hangs into the gap and only needs a little more.
    private static func gap(under line: String) -> CGFloat { max(gap, Ruler.drop(line) + 0.06) }
    private static func room(_ cap: CGFloat, _ width: CGFloat, _ price: CGFloat) -> CGFloat { max(width * 0.3, width - cap * 1.12 * price) }
    private static func priceRow(_ width: CGFloat, _ height: CGFloat) -> CGFloat { min(height * 0.46, width * 0.6) }

    /// `price` runs from 1, room kept for it, to 0, the words take all the space. In between, the letters stretch.
    /// `shown` is how much of the last line has been painted, a whole letter at a time. Everything stands where it will once it's all there.
    public init(_ plan: Plan, width: CGFloat, height: CGFloat, price: CGFloat = 0, shown: Double = 1) {
        guard width > 1, height > 1, !plan.lines.isEmpty else { return }
        let inline = plan.below ? 0 : price, row = plan.below ? Self.priceRow(width, height) * price : 0
        var caps = Self.caps(plan.lines, width: width, height: height - row, price: inline)
        if plan.typed, caps.count == 1 { caps[0] = min(caps[0], max(Self.caps(plan.lines + plan.lines, width: width, height: height - row, price: inline)[0], width * 0.36)) }
        var y: CGFloat = 0
        for (i, cap) in caps.enumerated() {
            let last = i == caps.count - 1, space = last ? Self.room(cap, width, inline) : width
            let stretch = Ruler.stretch(plan.lines[i], cap: cap, width: space)
            let path = SignFace.outline(plan.lines[i], cap: cap, stretch: stretch), box = path.boundingBoxOfPath
            guard box.width > 0 else { continue }
            // The table is a few points out at most. Take up the slack so both edges line up.
            let trim = min(1.03, max(0.97, space / box.width))
            // Accents rise above the letters; give them room instead of letting them touch the line above.
            y += cap * Ruler.rise(plan.lines[i])
            var place = CGAffineTransform(a: trim, b: 0, c: 0, d: -1, tx: -box.minX * trim, ty: 0)
            let letters = last ? Int((Double(plan.lines[i].count) * shown).rounded()) : plan.lines[i].count
            let painted = letters < plan.lines[i].count ? SignFace.outline(String(plan.lines[i].prefix(max(0, letters))), cap: cap, stretch: stretch) : path
            lines.append(Line(path: painted.copy(using: &place)!, baseline: y, height: cap, width: box.width * trim))
            self.height = y
            tail = cap * Ruler.drop(plan.lines[i])
            if last, !plan.below { self.price = CGRect(x: min(width - cap, box.width * trim + cap * 0.12), y: y - cap, width: cap, height: cap) }
            y += cap * Self.gap(under: plan.lines[i])
        }
        if plan.below, price > 0 {
            let top = self.height + min(height * 0.05, 28) + (caps.last ?? 0) * Ruler.drop(plan.lines.last!), size = min(height - top, width)   // a short word leaves room for a bigger price
            self.price = CGRect(x: 0, y: top, width: size, height: size)
            self.height = top + size
        }
    }

    /// The tallest letters that fit: every line reaches both edges, and together they fill the height.
    private static func caps(_ words: [String], width: CGFloat, height: CGFloat, price: CGFloat) -> [CGFloat] {
        let limits = words.enumerated().map { i, word -> (short: CGFloat, tall: CGFloat) in
            let per = Ruler.widths(word), extra = i == words.count - 1 ? 1.12 * price : 0
            return (width / (per.last! / 100 + extra), width / (per.first! / 100 + extra))
        }
        func caps(_ target: CGFloat) -> [CGFloat] { limits.map { min(max(target, min($0.short, target * 1.5)), $0.tall) } }
        func total(_ caps: [CGFloat]) -> CGFloat { zip(caps, words).reduce(0) { $0 + $1.0 * Ruler.rise($1.1) } + zip(caps, words).dropLast().reduce(0) { $0 + $1.0 * gap(under: $1.1) } }
        var low: CGFloat = 1, high = height
        for _ in 0..<18 { let middle = (low + high) / 2; if total(caps(middle)) <= height { low = middle } else { high = middle } }
        return caps(low)
    }

    /// Tries every sensible way to break the words and keeps the one that covers the most board.
    public static func plan(_ sign: [String], width: CGFloat, height: CGFloat, priced: Bool) -> Plan {
        guard width > 1, height > 1, let first = sign.first else { return Plan(lines: sign) }
        var breaks = [sign]
        let words = first.split(separator: " ").map(String.init)
        if sign.count == 1, words.count > 1, words.count <= 8 {
            breaks = (0..<(1 << (words.count - 1))).compactMap { cuts in
                guard cuts.nonzeroBitCount < 4 else { return nil }
                return words.dropFirst().enumerated().reduce(into: [words[0]]) { lines, next in
                    if cuts >> next.offset & 1 == 1 { lines.append(next.element) } else { lines[lines.count - 1] += " " + next.element }
                }
            }
        }
        func cover(_ plan: Plan) -> CGFloat {
            let row = plan.below ? priceRow(width, height) : 0, inline: CGFloat = priced && !plan.below ? 1 : 0
            let caps = caps(plan.lines, width: width, height: height - row, price: inline)
            let price = plan.below ? min(width, height - caps.reduce(0) { $0 + $1 * (1 + gap) }) : inline * caps.last!
            // A line of one or two letters can grow huge. That covers the board, but nobody walks for an "in", so if it stands out from the rest it doesn't count.
            let rest = zip(caps, plan.lines).filter { $0.1.count > 2 }.map(\.0).max() ?? .infinity, loud = zip(caps, plan.lines).map { $0.1.count < 3 && $0.0 > rest * 1.15 }
            let tooSmall = priced && price < 58, covered = zip(caps, loud).reduce(0) { $0 + ($1.1 ? 0 : $1.0 * width) }
            return (covered + price * price * 0.6) * (1 - 0.05 * CGFloat(plan.lines.count - 1)) * (tooSmall ? 0.5 : 1) * (loud.contains(true) ? 0.5 : 1)
        }
        return breaks.flatMap { lines in priced ? [Plan(lines: lines), Plan(lines: lines, below: true)] : [Plan(lines: lines)] }
            .map { ($0, cover($0)) }.max { $0.1 < $1.1 }!.0
    }
}

/// Remembers how wide each word is at a few widths of the letters, so a sign can be re-cut on every frame of an animation.
enum Ruler {
    private struct Entry { var widths: [CGFloat]; var rise, drop: CGFloat }
    private static let steps: [CGFloat] = [0, 0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 1]
    private static let store = Mutex<[String: Entry]>([:])

    private static func entry(_ text: String) -> Entry {
        if let known = store.withLock({ $0[text] }) { return known }
        let boxes = steps.map { SignFace.outline(text, cap: 100, stretch: $0).boundingBoxOfPath }
        var widths = boxes.map { max($0.width, 1) }
        for i in 1..<widths.count { widths[i] = max(widths[i], widths[i - 1]) }
        let top = boxes.map(\.maxY).max()!, tail = -boxes.map(\.minY).min()!
        let entry = Entry(widths: widths, rise: top > 110 ? top / 100 : 1, drop: tail > 5 ? tail / 100 : 0)
        store.withLock { if $0.count > 600 { $0.removeAll() }; $0[text] = entry }
        return entry
    }
    static func widths(_ text: String) -> [CGFloat] { entry(text).widths }
    static func rise(_ text: String) -> CGFloat { entry(text).rise }
    static func drop(_ text: String) -> CGFloat { entry(text).drop }
    /// Only our own face can be cut wider. Other scripts are scaled to fit instead.
    static func stretches(_ text: String) -> Bool { let w = widths(text); return w.last! > w.first! * 1.1 }
    static func stretch(_ text: String, cap: CGFloat, width: CGFloat) -> CGFloat {
        let widths = widths(text), wanted = width * 100 / cap
        guard let i = widths.indices.dropFirst().first(where: { widths[$0] >= wanted }) else { return 1 }
        let span = widths[i] - widths[i - 1]
        return span <= 0 ? steps[i] : max(0, steps[i - 1] + (steps[i] - steps[i - 1]) * (wanted - widths[i - 1]) / span)
    }
}

/// The letters of a sign as one shape, so they stretch smoothly when their space or the price changes.
public struct SignShape: Shape {
    var plan: Board.Plan
    var price: CGFloat
    public init(_ plan: Board.Plan, price: CGFloat = 0) { self.plan = plan; self.price = price }
    public var animatableData: CGFloat { get { price } set { price = newValue } }
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        for line in Board(plan, width: rect.width, height: rect.height, price: price).lines { path.addPath(Path(line.path).offsetBy(dx: rect.minX, dy: rect.minY + line.baseline)) }
        return path
    }
}

/// How much of a sign has been painted so far: its lines go up one after another, each from left to right. Laid over a `SignShape` as a mask.
public struct StrokesShape: Shape {
    var plan: Board.Plan
    /// From 0, nothing yet, to 1, all of it.
    var share: Double
    public init(_ plan: Board.Plan, share: Double) { self.plan = plan; self.share = share }
    public var animatableData: Double { get { share } set { share = newValue } }
    public func path(in rect: CGRect) -> Path {
        let lines = Board(plan, width: rect.width, height: rect.height).lines
        var path = Path()
        for (i, line) in lines.enumerated() {
            let box = line.path.boundingBoxOfPath.offsetBy(dx: rect.minX, dy: rect.minY + line.baseline).insetBy(dx: -1, dy: -1)
            path.addRect(CGRect(x: box.minX, y: box.minY, width: box.width * Moment.painted(i, of: lines.count, at: share), height: box.height))
        }
        return path
    }
}

/// Lettering for a page that scrolls. It reaches both edges and takes only the height it needs, up to a share of its width.
public struct WideSign: Shape {
    var plan: Board.Plan?
    var words: [String]
    var tallest: CGFloat
    /// The most height it can take whatever its width, for lettering on a tile.
    var most = CGFloat.infinity
    /// How much of the last line has been painted, a letter at a time.
    var shown = 1.0
    /// These lines, just as they are.
    public init(lines: [String], tallest: CGFloat = 0.6) { plan = Board.Plan(lines: lines); words = lines; self.tallest = tallest }
    /// Broken into lines however fills the space best.
    public init(breaking words: [String], tallest: CGFloat = 0.6) { self.words = words; self.tallest = tallest }

    /// How wide they are at that height with letters of the usual cut, for something that stands right after them. With more room than that they'd be cut wider to fill it.
    public static func width(of lines: [String], upTo most: CGFloat) -> CGFloat { lines.map { Ruler.widths($0)[4] / 100 / Ruler.rise($0) * most / CGFloat(lines.count) }.max() ?? 0 }
    /// These lines, no taller than this together.
    public init(lines: [String], upTo most: CGFloat, shown: Double = 1) { self.init(lines: lines, tallest: 4); self.most = most; self.shown = shown }

    public var animatableData: Double { get { shown } set { shown = newValue } }
    private func board(_ width: CGFloat) -> Board {
        let height = min(most, width * tallest)
        return Board(plan ?? Board.plan(words, width: width, height: height, priced: false), width: width, height: height, shown: shown)
    }
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        let width = min(max(proposal.width ?? 320, 1), 2000)
        let board = board(width)
        return CGSize(width: width, height: board.height + board.tail)
    }
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        for line in board(rect.width).lines { path.addPath(Path(line.path).offsetBy(dx: rect.minX, dy: rect.minY + line.baseline)) }
        return path
    }
}

/// Detour Sign, plus the system's rounded face for scripts it doesn't cover.
package enum SignFace {
    static let url = Bundle.module.url(forResource: "Fonts/DetourSign", withExtension: "ttf")!
    static let widths: ClosedRange<CGFloat> = 25...151
    // Narrow letters are drawn lighter so their insides stay open.
    static let weights: ClosedRange<CGFloat> = 720...940
    // Core Text descriptors never change once made, so sharing them between threads is safe.
    nonisolated(unsafe) private static let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as! [CTFontDescriptor])[0]
    private static let capRatio = CTFontGetCapHeight(CTFontCreateWithFontDescriptor(descriptor, 1000, nil)) / 1000

    static func font(cap: CGFloat, stretch: CGFloat) -> CTFont {
        let axes: [NSNumber: NSNumber] = [
            tag("wdth"): NSNumber(value: widths.lowerBound + (widths.upperBound - widths.lowerBound) * stretch),
            tag("wght"): NSNumber(value: weights.lowerBound + (weights.upperBound - weights.lowerBound) * min(1, stretch * 2)),
        ]
        let d = CTFontDescriptorCreateCopyWithAttributes(descriptor, [
            kCTFontVariationAttribute: axes, kCTFontCascadeListAttribute: [fallback],
        ] as CFDictionary)
        return CTFontCreateWithFontDescriptor(d, cap / capRatio, nil)
    }

    nonisolated(unsafe) private static let fallback: CTFontDescriptor = {
        #if canImport(UIKit)
        let system = UIFont.systemFont(ofSize: 12, weight: .black).fontDescriptor
        #else
        let system = NSFont.systemFont(ofSize: 12, weight: .black).fontDescriptor
        #endif
        return (system.withDesign(.rounded) ?? system) as CTFontDescriptor
    }()

    static func tag(_ name: String) -> NSNumber { NSNumber(value: name.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }) }

    package static func outline(_ text: String, cap: CGFloat, stretch: CGFloat) -> CGPath {
        let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font(cap: cap, stretch: stretch)]
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count), spots = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &spots)
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
            for i in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) { path.addPath(glyph, transform: .init(translationX: spots[i].x, y: spots[i].y)) }
            }
        }
        return path
    }
}
#endif
