#if canImport(SwiftUI)
import SweetWalkCore
import SwiftUI

extension Path {
    /// The one ray there is: round at both ends, and narrower where it starts.
    package mutating func addRay(_ ray: Burst.Ray) {
        let out = CGPoint(x: sin(ray.angle), y: -cos(ray.angle)), start = CGPoint(x: ray.x, y: ray.y), end = CGPoint(x: ray.x + out.x * ray.length, y: ray.y + out.y * ray.length)
        let narrow = ray.narrow + ray.soft, wide = ray.wide + ray.soft, side = Angle(radians: ray.angle)
        // Up one side, round the wide end, down the other, and round the narrow one.
        move(to: CGPoint(x: start.x + out.y * narrow, y: start.y - out.x * narrow))
        addLine(to: CGPoint(x: end.x + out.y * wide, y: end.y - out.x * wide))
        addArc(center: end, radius: wide, startAngle: side + .degrees(180), endAngle: side + .degrees(360), clockwise: false)
        addArc(center: start, radius: narrow, startAngle: side, endAngle: side + .degrees(180), clockwise: false)
        closeSubpath()
    }
}

/// One ray for every minute, standing in a ring.
public struct RingShape: Shape {
    var minutes: Int
    var inner: Double
    /// Just one of the rays, for when they take turns.
    var only: Int?
    public init(minutes: Int, inner: Double = 0.66, only: Int? = nil) { self.minutes = minutes; self.inner = inner; self.only = only }
    public func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        var path = Path()
        for (i, ray) in Burst.round(minutes, size: size, inner: inner).enumerated() where only == nil || only == i { path.addRay(ray) }
        return path.offsetBy(dx: rect.midX - size / 2, dy: rect.midY - size / 2)
    }
}

/// One ray for every minute, standing side by side: the walk, as it is on the lock screen.
public struct LineShape: Shape {
    var minutes: Int
    public init(minutes: Int) { self.minutes = minutes }
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        for ray in Burst.line(minutes, width: rect.width, height: rect.height) { path.addRay(ray) }
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// The same rays from offer to finish. They stand in a ring under the words, move to the middle and breathe there for the walk,
/// and burst out from behind the word that fills the board.
public struct RaysShape: Shape {
    /// Where everything goes on a board of a given size. The words and the rays both ask here, so they always agree.
    public struct Places: Sendable {
        /// The most height the words can have.
        public var words: CGFloat
        /// The ring stands in the middle, halfway between the words and the facts, and those are at the foot.
        public var ring, facts, walk, burst: CGRect
        /// `margin` is how far the board goes on past its words, for rays that run to the edge of the screen. `sign` is how tall the words came out.
        /// `under` is kept free below the walk, for the sentence that goes with it.
        /// `told` is how tall the facts under the ring are. The ring gives way to them first, down to the smallest whose number can be read, and then the big words do.
        public init(_ size: CGSize, margin: CGFloat, sign: CGFloat = 0, under: CGFloat = 0, told: CGFloat = 0) {
            let below = told > 0 ? told + 16 : 0, round = max(44, min(size.width * 0.5, size.height * 0.38, 300, size.height - below - 26 - 60))
            words = max(1, size.height - below - round - 26)
            facts = CGRect(x: 0, y: size.height - told, width: size.width, height: told)
            let most = size.height - below - round
            ring = CGRect(x: (size.width - round) / 2, y: min(most, sign + max(0, most - sign) / 2), width: round, height: round)
            // In the middle of whatever is free between the words and the sentence, with room to breathe.
            let free = max(0, size.height - under - sign - 20), wide = max(40, min(size.width * 0.66, free * 0.9, 300)), foot = size.height - under
            walk = CGRect(x: (size.width - wide) / 2, y: min(sign + 20 + (free - wide) / 2, foot - wide), width: wide, height: wide)
            burst = CGRect(x: -margin, y: -margin * 1.6, width: size.width + margin * 2, height: size.height + margin * 1.6)
        }
    }

    var minutes: Int
    var margin: CGFloat
    /// How tall the words of the sign are, and how tall the word is that the rays burst from.
    var sign, word: CGFloat
    /// 0 is the ring on the plan, 1 is the one for the walk.
    var flat: Double
    /// 0 is the ring or the walk, 1 is the burst.
    var out: Double
    /// Which rays to draw, counted from the top like a clock, so the minutes walked and the minutes left can be two layers.
    var range: Range<Int>?
    /// How far they've lit up, one after another from the top, once round. 1 is all of them.
    var lit: Double
    var under, told: CGFloat
    /// How deep the ring is breathing in on the walk. See `Breath`.
    var breath: Double

    public init(minutes: Int, margin: CGFloat, sign: CGFloat, word: CGFloat, flat: Double, out: Double, range: Range<Int>? = nil, lit: Double = 1, under: CGFloat = 0, told: CGFloat = 0, breath: Double = 0) {
        self.minutes = minutes; self.margin = margin; self.sign = sign; self.word = word; self.flat = flat; self.out = out; self.range = range; self.lit = lit; self.under = under; self.told = told; self.breath = breath
    }
    public var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, Double>> {
        get { AnimatablePair(AnimatablePair(flat, out), AnimatablePair(AnimatablePair(sign, word), lit)) }
        set { flat = newValue.first.first; out = newValue.first.second; sign = newValue.second.first.first; word = newValue.second.first.second; lit = newValue.second.second }
    }

    public func path(in rect: CGRect) -> Path {
        guard rect.width > 1, rect.height > 1 else { return Path() }
        let places = Places(rect.size, margin: margin, sign: sign, under: under, told: told), count = max(1, minutes)
        func moved(_ rays: [Burst.Ray], _ to: CGRect) -> [Burst.Ray] { rays.map { var r = $0; r.x += to.minX; r.y += to.minY; return r } }
        let ring = moved(Burst.round(count, size: places.ring.width), places.ring), walk = moved(Burst.round(count, size: places.walk.width).map { $0.breathed(breath, size: places.walk.width) }, places.walk)
        // Each goes to the one that points most nearly the same way, so they don't cross on the way out.
        let shout = moved(Burst.shout(count, width: places.burst.width, height: places.burst.height, word: word), places.burst).sorted { $0.angle < $1.angle }
        let clock = Moment.clockwise(count), on = range.map { Set(clock[$0.clamped(to: 0..<count)]) } ?? (lit < 1 ? Set(clock.prefix(Moment.lit(count, at: lit))) : nil)
        var path = Path()
        for i in 0..<count where on?.contains(i) ?? true {
            var ray = ring[i].toward(walk[i], flat)
            // A word too tall to leave any room has no rays, so they shrink to nothing where they are.
            if out > 0 { if i < shout.count { ray = ray.toward(shout[i], out) } else if out < 1 { ray.length *= 1 - out } else { continue } }
            path.addRay(ray)
        }
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Rays from behind a word that stays put: the first screen and the posters.
public struct ShoutShape: Shape {
    var rays: Int
    var word: CGFloat
    /// From 0, still behind the word, to 1, all the way out.
    var grown: Double
    /// Where they set off by themselves: how many seconds ago that board came up.
    var since: Double
    public init(rays: Int, word: CGFloat, grown: Double = 1, since: Double = Burst.settled) { self.rays = rays; self.word = word; self.grown = grown; self.since = since }
    public var animatableData: AnimatablePair<Double, Double> { get { AnimatablePair(grown, since) } set { grown = newValue.first; since = newValue.second } }
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        // One that has no length yet is still behind the word.
        for ray in Burst.setOff(Burst.shout(rays, width: rect.width, height: rect.height, word: word, grown: grown), after: since) where ray.length > 0 { path.addRay(ray) }
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Rays all the way round something in the middle, for the moments where color goes all out. `turn` is which color this is, of how many that take turns. `floor` is how far below the middle they may reach, where they'd come out again under a button.
public struct AroundShape: Shape {
    var rays: Int, clear: CGSize, reach: CGFloat, turn: Int?, of: Int, grown: Double, floor: CGFloat?
    public init(rays: Int = 20, clear: CGSize, reach: CGFloat, turn: Int? = nil, of: Int = 5, grown: Double = 1, floor: CGFloat? = nil) { self.floor = floor; self.rays = rays; self.clear = clear; self.reach = reach; self.turn = turn; self.of = of; self.grown = grown }
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        for (i, ray) in Burst.around(rays, size: 0, wide: clear.width, high: clear.height, reach: reach, grown: grown, floor: floor.map(Double.init)).enumerated() where ray.length > 0 && (turn == nil || i % of == turn) { path.addRay(ray) }
        return path.offsetBy(dx: rect.midX, dy: rect.midY)
    }
}

/// The minutes there, inside a ring with one ray for each.
public struct MinutesRing: View {
    var minutes: Int
    var way: Way?
    public init(minutes: Int, way: Way? = .foot) { self.minutes = minutes; self.way = way }
    public var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height)
            ZStack {
                RingShape(minutes: minutes)
                MinutesNumber(minutes: minutes, way: way, size: size)
            }
            .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}
/// The number that stands inside a ring this size, and what it's minutes of. "8 MIN" by itself could have been all of it, or how long to stay, so a walk says so too.
public struct MinutesNumber: View {
    var minutes: Int
    /// Nil where on foot and by bike are both fine, and nobody knows yet which it'll be.
    var way: Way?
    var size: CGFloat
    public init(minutes: Int, way: Way? = .foot, size: CGFloat) { self.minutes = minutes; self.way = way; self.size = size }
    public var body: some View {
        VStack(spacing: size * Self.gap) { ForEach(Array(Self.lines(minutes, way).enumerated()), id: \.offset) { PaintedText($0.element.text, cap: size * $0.element.cap, stretch: $0.element.stretch) } }
    }
    nonisolated static let gap = 0.05
    /// One under the other: the words, how tall they are next to the ring, and how wide. A long one like "CAMINA" is painted narrower, or it would reach into the rays.
    nonisolated static func lines(_ minutes: Int, _ way: Way?) -> [(text: String, cap: Double, stretch: Double)] {
        [("\(minutes)", way == nil ? 0.25 : 0.21, 0.45), ("MIN", 0.085, 0.6)] + (way.map { [($0.sign, 0.085, $0.sign.count > 5 ? 0.35 : 0.6)] } ?? [])
    }
}

/// The number counts up along with the rays when they light up.
public struct CountedMinutes: View, Animatable {
    var minutes: Int, way: Way?, size: CGFloat, lit: Double
    public init(minutes: Int, way: Way?, size: CGFloat, lit: Double) { self.minutes = minutes; self.way = way; self.size = size; self.lit = lit }
    public nonisolated var animatableData: Double { get { lit } set { lit = newValue } }
    public var body: some View { MinutesNumber(minutes: lit < 1 ? Moment.lit(max(1, minutes), at: lit) : minutes, way: way, size: size) }
}

/// The ring on a suggestion. Once, when somebody has had it in front of them for a moment, its rays turn into what it is and back.
public struct ShowingRing: View {
    var minutes: Int, way: Way?, show: Show
    /// How much room there is around its middle for what it turns into, which is wider than the ring.
    var room: CGSize
    /// Whether it's in front of them, and may move.
    var isSeen: Bool
    @State private var began: Date?
    @State private var isDone = false
    public init(minutes: Int, way: Way?, show: Show, room: CGSize, isSeen: Bool) { self.minutes = minutes; self.way = way; self.show = show; self.room = room; self.isSeen = isSeen }
    public var body: some View {
        ZStack {
            if let began {
                TimelineView(.animation) { time in
                    let since = max(0, time.date.timeIntervalSince(began))
                    ZStack {
                        ShowShape(show, minutes: minutes, room: room, since: since)
                        GeometryReader { space in let size = min(space.size.width, space.size.height); MinutesNumber(minutes: minutes, way: way, size: size).frame(width: size, height: size) }.opacity(Show.number(after: since))
                    }
                }
                .accessibilityHidden(true)
            } else { MinutesRing(minutes: minutes, way: way) }
        }
        .task(id: isSeen) {
            guard isSeen, !isDone, (try? await Task.sleep(for: .seconds(Show.waits))) != nil else { return }
            began = .now; isDone = true
            // Somebody who has swiped on or said yes finds the ring.
            _ = try? await Task.sleep(for: .seconds(Show.lasts)); began = nil
        }
    }
}
/// A walk's minutes while they show what it is, this many seconds in. See `Show`.
struct ShowShape: Shape {
    let show: Show, minutes: Int, room: CGSize, since: Double
    init(_ show: Show, minutes: Int, room: CGSize, since: Double) { self.show = show; self.minutes = minutes; self.room = room; self.since = since }
    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        guard size > 1 else { return Path() }
        var path = Path()
        for strand in show.strands(minutes, size: size, wide: room.width, high: room.height, after: since) { path.addStrand(strand) }
        return path.offsetBy(dx: rect.midX, dy: rect.midY)
    }
}
extension Path {
    /// A line with a width at each of its points, and round ends.
    mutating func addStrand(_ strand: Show.Strand) {
        let at = strand.points, last = at.count - 1
        guard last > 0 else { return }
        func way(_ i: Int) -> Double { let a = at[max(0, i - 1)], b = at[min(last, i + 1)]; return atan2(b.y - a.y, b.x - a.x) }
        func off(_ i: Int, _ turn: Double) -> CGPoint { let to = way(i) + turn; return CGPoint(x: at[i].x + strand.half[i] * cos(to), y: at[i].y + strand.half[i] * sin(to)) }
        var edge = (0...last).map { off($0, -.pi / 2) }
        edge += (1..<6).map { off(last, -.pi / 2 + .pi * Double($0) / 6) }
        edge += (0...last).reversed().map { off($0, .pi / 2) }
        edge += (1..<6).map { off(0, .pi / 2 + .pi * Double($0) / 6) }
        addLines(edge); closeSubpath()
    }
}

/// A day out: a small board in the colors of what it was for, with a ray for every minute and a word or number in the middle.
public struct DayTile: View {
    var label: String
    var minutes: Int
    var paint: Paint
    @Environment(\.accessibilityDifferentiateWithoutColor) private var needsSigns
    public init(_ label: String, minutes: Int, paint: Paint) { self.label = label; self.minutes = minutes; self.paint = paint }
    public var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height), sign = needsSigns ? Purpose.of(tile: paint)?.sign : nil
            ZStack {
                RingShape(minutes: minutes, inner: 0.6)
                if let sign { Image(systemName: sign).font(.system(size: size * 0.2, weight: .bold)).offset(y: size * 0.15) }
                Text(label).font(.system(size: size * 0.32, weight: .black, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1).frame(maxWidth: size * 0.5).offset(y: sign == nil ? 0 : -size * 0.1)
            }
            .foregroundStyle(paint.paintColor)
            .frame(width: size, height: size)
            .background(paint.groundColor, in: .rect(cornerRadius: size * 0.24))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
#endif
