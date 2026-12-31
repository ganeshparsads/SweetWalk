import Foundation

/// What a suggestion's minutes do once, to show what it is: they rise as steam over dumplings, and then they're minutes again.
/// The ring is up first, so how long it takes can be read from the start.
public enum Show: CaseIterable, Sendable {
    case steam, sound, waves, drips
    /// Two rings that come closer.
    case friends
    /// In the wind. The flowers open.
    case grass, flowers
    /// Footsteps on a way that winds, for a trail and for just a walk.
    case path
    /// It goes down behind the water.
    case sun
    /// On a shelf, where they lean one after another.
    case books
    case record, curtain
    /// A frame, with strokes painted into it.
    case picture
    /// They rise under the roof of a museum.
    case columns
    /// It bounces from one side to the other.
    case ball
    case arcade
    /// A figure eight on the ice.
    case eight
    case peaks
    /// They open slowly.
    case petals
    /// It takes shape on the wheel.
    case pot
    /// Sushi, on its way past on the belt.
    case rolls
    /// They fall onto each other, bread last.
    case layers
    /// Leaves over a bowl.
    case salad
    /// It rolls out over a shop or a market.
    case awning

    /// How long the ring stands still first, and how long it takes until it does again.
    public static let waits = 0.8, lasts = 2.5

    public static func of(_ kind: Kind) -> Show {
        switch kind {
        case .somethingToEat, .bakery, .coffee, .tea, .breakfast, .soup, .noodles, .dumplings, .pizza, .tacos, .burgers, .curry: .steam
        case .iceCream, .chocolate: .drips
        case .sandwiches: .layers
        case .sushi: .rolls
        case .salad: .salad
        case .groceries, .farmersMarket, .shop, .market: .awning
        case .park, .playground, .dogPark: .grass
        case .garden, .plantShop, .flowers: .flowers
        case .trail, .somewhere: .path
        case .view: .sun
        case .water, .beach, .swimming: .waves
        case .liveMusic, .dancing: .sound
        case .bookshop, .library: .books
        case .recordShop: .record
        case .movies, .theater: .curtain
        case .art: .picture
        case .museum: .columns
        case .ballGames: .ball
        case .arcade: .arcade
        case .skating: .eight
        case .climbing: .peaks
        case .yoga: .petals
        case .pottery: .pot
        case .seeingSomeone: .friends
        }
    }

    /// How much of a ring it is by now: 1, then 0, then 1 again.
    public static func ring(after seconds: Double) -> Double { seconds < 1 ? 1 - part(seconds, 0, 0.5) : part(seconds, 1.55, 2.35) }
    /// How much of the number can be seen. It's gone before the rays cross it, and back once they're out of its way.
    public static func number(after seconds: Double) -> Double { seconds < 1 ? 1 - part(seconds, 0, 0.12) : part(seconds, 2.2, lasts) }

    /// One minute as a line, and half its width at each of its points. A ray is one that's straight.
    public struct Strand: Equatable, Sendable { public var points: [Burst.Point], half: [Double] }
    static let steps = 12

    /// All of them, this many seconds in, around the middle of a ring this large. They go one after another, from left to right.
    /// The thing itself may take more room than the ring: as much as there is around that middle, `wide` and `high`.
    public func strands(_ minutes: Int, size: Double, wide: Double, high: Double, after seconds: Double) -> [Strand] {
        let n = max(1, minutes), rays = Burst.round(n, size: size), share = Self.ring(after: seconds), room = Room(wide: wide, high: high)
        let drawn = Drawn(n: n, h: room.half, t: max(0, seconds - 0.2))
        return rays.enumerated().map { i, ray in
            let t = min(1, max(0, share * 1.35 - Double(i) / Double(n) * 0.35)), back = t * t * (3 - 2 * t), thing = drawn.line(i, of: self)
            var points: [Burst.Point] = [], half: [Double] = []
            for step in 0...Self.steps {
                let u = Double(step) / Double(Self.steps), it = thing(u), far = ray.length * u
                let x = ray.x - size / 2 + sin(ray.angle) * far, y = ray.y - size / 2 - cos(ray.angle) * far
                points.append(Burst.Point(x: lerp(it.x * room.scale, x, back), y: lerp(it.y * room.scale, y, back)))
                half.append(lerp(it.half * room.scale, lerp(ray.narrow, ray.wide, u) + ray.soft, back))
            }
            return Strand(points: points, half: half)
        }
    }

    /// Everything is drawn 262 wide around 0, and between 62 and 84 up and down from there. A card with less room than that gets it smaller, and never cut off.
    private struct Room {
        let scale: Double, half: Double
        init(wide: Double, high: Double) {
            scale = max(0.01, min(wide / 262, high / 2 / 62)); half = min(84, max(62, high / 2 / scale))
        }
    }
}

private func part(_ now: Double, _ from: Double, _ to: Double) -> Double { min(1, max(0, (now - from) / (to - from))) }
/// Fast first and then slower, and slow at both ends.
private func out(_ t: Double) -> Double { 1 - pow(1 - min(1, max(0, t)), 3) }
private func both(_ t: Double) -> Double { let t = min(1, max(0, t)); return t * t * (3 - 2 * t) }
/// Somewhere between 0 and 1, and always the same for the same ray.
private func any(_ i: Int) -> Double { let v = sin(Double(i) * 127.1 + 5610.6) * 43758.5453; return v - v.rounded(.down) }
private let round = 2 * Double.pi

/// The things, a line for each of `n` minutes. `h` is how far up and down there's room, and `t` how long they've been there.
private struct Drawn {
    let n: Int, h: Double, t: Double
    typealias At = (x: Double, y: Double, half: Double)
    typealias Line = (Double) -> At

    func line(_ i: Int, of show: Show) -> Line {
        switch show {
        case .steam: steam(i)
        case .sound: sound(i)
        case .waves: waves(i)
        case .drips: drips(i)
        case .friends: friends(i)
        case .grass: grass(i)
        case .flowers: flowers(i)
        case .path: path(i)
        case .sun: sun(i)
        case .books: books(i)
        case .record: record(i)
        case .curtain: curtain(i)
        case .picture: picture(i)
        case .columns: columns(i)
        case .ball: ball(i)
        case .arcade: arcade(i)
        case .eight: eight(i)
        case .peaks: peaks(i)
        case .petals: petals(i)
        case .pot: pot(i)
        case .rolls: rolls(i)
        case .layers: layers(i)
        case .salad: salad(i)
        case .awning: awning(i)
        }
    }

    // MARK: What they're made of

    /// From 0 to 1 for the first to the last of `count`, and in the middle for one alone.
    private func along(_ i: Int, _ count: Int) -> Double { count > 1 ? Double(i) / Double(count - 1) : 0.5 }
    /// Side by side, this far out on both sides.
    private func across(_ i: Int, _ count: Int, _ far: Double) -> Double { lerp(-far, far, along(i, count)) }
    /// As wide as they can be with room between them.
    private func thin(_ count: Int, _ share: Double, _ most: Double) -> Double { min(most, 262 / Double(count) * share) }
    private func straight(_ x: Double, _ y: Double, _ toX: Double, _ toY: Double, _ half: Double) -> Line { { u in (lerp(x, toX, u), lerp(y, toY, u), half) } }
    /// Out from a middle, at an angle that begins at the top.
    private func from(_ x: Double, _ y: Double, _ angle: Double, _ near: Double, _ far: Double, _ half: @escaping (Double) -> Double) -> Line {
        { u in let r = lerp(near, far, u); return (x + sin(angle) * r, y - cos(angle) * r, half(u)) }
    }
    /// How many of `n` are in group `k` when they take turns.
    private func turns(_ n: Int, _ k: Int, of groups: Int) -> Int { (n - k + groups - 1) / groups }
    private func whole(_ share: Double, least: Int) -> Int { min(n, max(least, Int((Double(n) * share).rounded()))) }

    // MARK: The things

    private func steam(_ i: Int) -> Line {
        let x = across(i, n, 125), side = abs((Double(i) + 0.5) / Double(n) * 2 - 1), long = 2 * h * (1 - 0.28 * side * side) * (i % 2 == 0 ? 1 : 0.6), half = thin(n, 0.36, 4.2)
        return { u in (x - 7 * sin(u * long / 26 - t * 4.2), h - long * u, half * (0.6 + 0.4 * min(1, u * 1.6))) }
    }
    private func sound(_ i: Int) -> Line {
        let place = Double(i), loud = abs(sin(place * 0.83 + 0.5 + t * 5.5) * cos(place * 0.31 + 0.2 + t * 3.1)), x = across(i, n, 127)
        return straight(x, h, x, h - 16 - (2 * h - 20) * min(1, loud + 0.2 * any(i)), thin(n, 0.36, 4.6))
    }
    private func waves(_ i: Int) -> Line {
        let rows = min(3, n), each = (n + rows - 1) / rows, row = i / each, wide = 256 / Double(each), x = -131 + Double(i % each) * wide + (row % 2 == 1 ? 8 : 0)
        let y = rows == 1 ? 0 : (Double(row) / Double(rows - 1) * 2 - 1) * h * 0.62, half = min(4.2, wide * 0.14), gap = min(12, wide * 0.35)
        return { u in (x + (wide - gap) * u, y + sin(u * round - t * 5) * 7, half * (0.75 + 0.5 * sin(u * .pi))) }
    }
    private func drips(_ i: Int) -> Line {
        let x = across(i, n, 127), long = (i % 2 == 0 ? 0.5 + 0.5 * any(i) : 0.16 + 0.34 * any(i)) * 2 * h * min(1, 0.45 + t * 0.5), half = thin(n, 0.38, 5.2)
        return { u in (x, -h + long * u, half * (0.62 + 0.38 * u * u)) }
    }
    private func friends(_ i: Int) -> Line {
        let half = (n + 1) / 2, isLeft = i < half, many = max(1, isLeft ? half : n - half), x = (isLeft ? -1.0 : 1) * lerp(92, 42, both(part(t, 0.2, 1.15))), wide = min(1, 9 / Double(many))
        return from(x, 0, round * (Double(isLeft ? i : i - half) + 0.5) / Double(many), 24, i % 2 == 0 ? 52 : 44) { lerp(2.4, 4.6, $0) * wide }
    }
    private func grass(_ i: Int) -> Line {
        let x = across(i, n, 118), long = 2 * h * (0.42 + 0.5 * any(i)), bend = (sin(t * 3.6 - x / 42) * 24 + 8) * long / h / 1.5, half = thin(n, 0.4, 5.4)
        return { u in (x + bend * u * u, h - long * u, half * (1.05 - 0.85 * u)) }
    }
    private func flowers(_ i: Int) -> Line {
        let k = max(1, whole(0.125, least: 1)), f = i % k, j = i / k, petals = max(1, turns(n, f, of: k) - 1), apart = min(84, 250 / Double(k)), small = min(1, apart / 74)
        let sway = sin(t * 2.6 + Double(f) * 1.3) * 7, x = (Double(f) - Double(k - 1) / 2) * apart, y = -h * (f % 2 == 1 ? 0.5 : 0.2) + 4, late = Double(f) / Double(k) * 0.36, open = out(part(t, 0.1 + late, 0.8 + late))
        if j == 0 { return { u in (x + sway * (1 - (1 - u) * (1 - u)) + sin(u * 3) * 4 * small, lerp(h, y + (15 + 21 * open) * small, u), 4 * small) } }
        let wide = min(8.4, 62 / Double(petals)) * small
        return from(x + sway, y, Double(j - 1) / Double(petals) * round + t * 0.5, 10 * small, (13 + 21 * open) * small) { lerp(min(3.2, wide), wide, $0) * (0.45 + 0.55 * open) }
    }
    private func path(_ i: Int) -> Line {
        let p = ((Double(i) + t * 2.2) / Double(n)).truncatingRemainder(dividingBy: 1)
        func on(_ p: Double) -> (x: Double, y: Double) { (-128 + 256 * p, -sin(p * round) * h * 0.6) }
        let a = on(p), b = on(p + 0.01), way = atan2(b.y - a.y, b.x - a.x), side = i % 2 == 0 ? -9.0 : 9, x = a.x - sin(way) * side, y = a.y + cos(way) * side
        // Each comes and goes at the two ends, where the way does.
        let there = min(1, p * 9, (1 - p) * 9), long = min(9, 150 / Double(n)) * there, half = min(1, 40 / Double(n))
        return { u in (x + cos(way) * (u * 2 - 1) * long, y + sin(way) * (u * 2 - 1) * long, (3.6 + 2 * u) * there * half + 0.05) }
    }
    private func sun(_ i: Int) -> Line {
        let m = max(1, whole(0.62, least: 1)), water = h * 0.36
        if i < m {
            let wide = min(6.0, 94 / Double(m)), tall = h / 84, ray = from(0, lerp(-h * 0.08, h * 0.42, both(part(t, 0, 1.5))), (along(i, m) - 0.5) * .pi * 1.12, 30 * tall, (i % 2 == 0 ? 80 : 62) * tall) { lerp(min(2.4, wide), wide, $0) }
            return { u in let it = ray(u); return (it.x, min(it.y, water - 5), it.half) }
        }
        let k = i - m, row = k % 3, each = max(1, turns(n - m, row, of: 3)), wide: Double = [236, 176, 110][row], one = wide / Double(each)
        let x = -wide / 2 + (Double(k / 3) + 0.5) * one + sin(t * 3 + Double(row) * 2) * 6, y = water + 7 + Double(row) * 15
        return straight(x - one * 0.36, y, x + one * 0.36, y, min(3.6, one * 0.12))
    }
    private func books(_ i: Int) -> Line {
        if i == n - 1 { return straight(-126, h - 4, 126, h - 4, 4) }
        let m = Double(n - 1), one = 226 / m, x = -122 + (Double(i) + 0.5) * one, long = (2 * h - 12) * (0.6 + 0.36 * any(i + 3)), half = min(9, one * (0.28 + 0.12 * any(i)))
        let d = t * 2 - 0.2 - Double(i) / m * 1.5, lean = d > 0 && d < 1 ? 0.36 * sin(d * .pi) : 0
        return { u in (x + sin(lean) * long * u, h - 12 - half - cos(lean) * (long - 2 * half) * u, half) }
    }
    private func record(_ i: Int) -> Line {
        // The farther out a groove is, the more pieces it's in, so all of them are about as long.
        let rings = min(4, max(1, Int((Double(n) / 5).rounded()))), all = rings * (rings + 1)
        var each = (1...rings).map { max(1, 2 * $0 * n / all) }; each[rings - 1] += n - each.reduce(0, +)
        var ring = 0, k = i; while ring < rings - 1, k >= each[ring] { k -= each[ring]; ring += 1 }
        let r = rings > 1 ? lerp(17, h * 0.97, Double(ring) / Double(rings - 1)) : h * 0.6, one = round / Double(max(1, each[ring])), a = Double(k) * one + t * 3.4 + Double(ring) * 0.9, long = max(one * 0.4, one - 15 / r), half = min(4, one * r * 0.2)
        return { u in (cos(a + long * u) * r, sin(a + long * u) * r, half) }
    }
    private func curtain(_ i: Int) -> Line {
        let open = both(part(t, 0.3, 1.15)), q = (Double(i) + 0.5) / Double(n) * 2 - 1, side = q < 0 ? -1.0 : 1, k = abs(q), x = side * lerp(k * 127, 86 + k * 41, open), half = thin(n, 0.4, 6) * lerp(1, 0.62, open), place = Double(i) * 1.9, long = 2 * h - 8 - (i % 2 == 0 ? 0 : 8)
        return { u in (x + sin(u * 4 + place) * 3 - side * open * (1 - k) * sin(u * .pi) * 26, -h + 4 + long * u, half) }
    }
    private func picture(_ i: Int) -> Line {
        let m = max(1, whole(0.6, least: 1)), wide = 118.0, high = h - 5
        if i < m {
            let all = 4 * (wide + high), one = all / Double(m), start = Double(i) * one
            return { u in
                var s = (start + one * (0.12 + 0.76 * u)).truncatingRemainder(dividingBy: all); let half = min(4.6, one * 0.2)
                if s < 2 * wide { return (-wide + s, -high, half) }; s -= 2 * wide
                if s < 2 * high { return (wide, -high + s, half) }; s -= 2 * high
                return s < 2 * wide ? (wide - s, high, half) : (-wide, high - (s - 2 * wide), half)
            }
        }
        let k = Double(i - m), count = Double(n - m), apart = min(24, 170 / count), x = (k - (count - 1) / 2) * apart, done = out(part(t, 0.1 + k / count * 0.8, 0.45 + k / count * 0.8)), half = min(5.6, apart * 0.33)
        return { u in (x + (u * done - 0.5) * 44, high * 0.55 - high * 1.1 * u * done + sin(u * 5) * 3, half * (0.5 + 0.5 * sin(u * .pi))) }
    }
    private func columns(_ i: Int) -> Line {
        let roof = min(n, max(3, whole(0.22, least: 1)))
        if i < roof {
            let apart = min(13, h * 0.62 / Double(roof)), late = Double(i) / Double(roof) * 0.35, y = -h * 0.3 - Double(i) * apart - (1 - out(part(t, 0.35 + late, 0.75 + late))) * h * 0.14, wide = lerp(124, 18, along(i, roof))
            return straight(-wide, y, wide, y, min(4, apart * 0.31))
        }
        let k = i - roof, m = n - roof, count = min(6, max(1, Int((Double(m) / 3).rounded()))), c = min(count - 1, k * count / m), first = (c * m + count - 1) / count, inIt = max(1, ((c + 1) * m + count - 1) / count - first)
        let apart = min(8, 32 / Double(inIt)), x = across(c, count, 106) + (Double(k - first) - Double(inIt - 1) / 2) * apart, late = Double(c) * 0.07
        return straight(x, h - 4, x, h - 4 - h * 1.12 * out(part(t, late, 0.45 + late)), min(2.9, apart * 0.36))
    }
    private func ball(_ i: Int) -> Line {
        let up = sin((t * 1.55).truncatingRemainder(dividingBy: 1) * .pi), x = -88 + min(1, t / 2) * 176, y = h - 34 - up * (2 * h - 68), flat = up < 0.18 ? 1 - 0.2 * (1 - up / 0.18) : 1, a = Double(i) / Double(n) * round + t * 3, wide = min(5, 90 / Double(n)), far = i % 2 == 0 ? 33.0 : 27
        return { u in let r = lerp(11, far, u); return (x + sin(a) * r / flat, y + (1 - flat) * 34 - cos(a) * r * flat, lerp(min(1.8, wide), wide, u)) }
    }
    private func arcade(_ i: Int) -> Line {
        let beat = Int(t * 6), side: Double = [-12, 0, 12, 0][beat % 4]
        if i == n - 1 { return straight(-13 + side * 2.4, h - 6, 13 + side * 2.4, h - 6, 6) }
        if i == n - 2 { let y = h - 22 - (t * 2).truncatingRemainder(dividingBy: 1) * h * 1.1; return straight(side * 2.4, y, side * 2.4, y - 12, 3.6) }
        let m = n - 2, rows = min(m, m > 60 ? 5 : m > 18 ? 3 : 2), row = i % rows, k = i / rows, each = turns(m, row, of: rows), apart = min(32, 216 / Double(each)), down = min(27, 81 / Double(rows))
        let x = (Double(k) - Double(each - 1) / 2) * apart + side, y = -h + 12 + Double(row) * down + (beat > 7 ? 6 : 0), wing = ((beat + k) % 2 == 0 ? -5.0 : 5) * min(1, apart / 20), half = min(5.4, apart * 0.22)
        return { u in (x + (u - 0.5) * apart * 0.56, y + abs(u - 0.5) * 2 * wing, half) }
    }
    private func eight(_ i: Int) -> Line {
        let p = Double(i) / Double(n) + t * 0.3, long = 0.72 / Double(n), most = min(5.6, 130 / Double(n))
        return { u in let a = (p + u * long) * round; return (116 * sin(a), h * 0.78 * sin(a * 2), most * (0.28 + 0.72 * u)) }
    }
    private func peaks(_ i: Int) -> Line {
        let k = (Double(i) + 0.5) / Double(n), high = max(1 - abs(k - 0.34) / 0.36, 0.72 - abs(k - 0.76) / 0.3, 0.06), x = across(i, n, 127)
        return straight(x, h - 3, x, h - 6 - (2 * h - 6) * high * out(part(t, k * 0.5, k * 0.5 + 0.5)), thin(n, 0.38, 6))
    }
    private func petals(_ i: Int) -> Line {
        let k = along(i, n) * 2 - 1, open = 0.12 + 0.88 * both(part(t, 0, 1.35)), angle = k * open * 1.45, long = h * 1.78 * (1 - 0.4 * k * k) * (i % 2 == 0 ? 1 : 0.74), curl = k * 0.3 * open, near = 0.2 + 0.06 * open, half = min(6.4, 88 / Double(n)) * (0.62 + 0.38 * open)
        return { u in let v = near + (1 - near) * u, a = angle + curl * (v - 1); return (sin(a) * long * v, h * 0.9 - cos(a) * long * v, min(1, half * 0.4) + half * sin(.pi * (0.1 + 0.88 * u))) }
    }
    private func pot(_ i: Int) -> Line {
        let k = along(i, n), y = h - 5 - (2 * h - 10) * k, neck = (k - 0.8) * (k - 0.8) / 0.012, shape = 46 + 34 * sin(k * 2.7 + 0.35) - 30 * exp(-neck) + (k > 0.92 ? 14 : 0)
        let wide = lerp(58, shape, both(part(t, 0, 1.4))), wobble = sin(t * 8 + k * 3) * 2.4, half = min(4.4, 2 * h / Double(n) * 0.33)
        return { u in ((u * 2 - 1) * wide + wobble, y + sin(u * .pi) * 5, half) }
    }
    private func rolls(_ i: Int) -> Line {
        let m = max(1, whole(0.76, least: 1)), count = min(3, max(1, Int((Double(m) / 6).rounded()))), slides = 26 - t * 24
        if i < m {
            // Rice inside seaweed.
            let f = i % count, j = i / count, all = turns(m, f, of: count), inside = all > 1 ? max(1, all / 3) : 0, isOut = j < all - inside, pieces = isOut ? all - inside : inside, r = isOut ? 33.0 : 12
            let one = round / Double(pieces), long = max(one * 0.4, one - (isOut ? 0.3 : 0.7)), a = Double(isOut ? j : j - (all - inside)) * one - t * 0.8, x = (Double(f) - Double(count - 1) / 2) * 86 + slides, half = min(isOut ? 5.4 : 5, one * r * 0.25)
            return { u in (x + cos(a + long * u) * r, -8 + sin(a + long * u) * r, half) }
        }
        let one = 262 / Double(n - m), x = -131 + ((Double(i - m) + 0.5) * one - t * 24 + 2620).truncatingRemainder(dividingBy: 262), there = min(1, (131 - abs(x)) / 16), long = min(one * 0.36, 40) * there
        return straight(x - long, 46, x + long, 46, min(4, one * 0.14) * there + 0.05)
    }
    private func layers(_ i: Int) -> Line {
        let rows = min(6, n, max(3, (n + 3) / 4)), row = i % rows, each = Double(turns(n, row, of: rows)), apart = min(22, (2 * h - 16) / Double(max(1, rows - 1))), isBread = row == 0 || row == rows - 1, wide = isBread ? 210.0 : 226, one = wide / each
        let late = Double(row) * 0.13, down = part(t, late, late + 0.42), y = max(-h + 4, (Double(rows - 1) / 2 - Double(row)) * apart - (1 - down * down) * (h + 40)), start = -wide / 2 + Double(i / rows) * one, wave = row % 2 == 1 && !isBread ? 5.0 : 0, dome = row == rows - 1 ? -9.0 : 0
        return { u in let x = start + one * (0.07 + 0.86 * u); return (x, y + wave * sin(x / 9) + dome * cos(x / wide * .pi), min(6.2, apart * 0.32, one * 0.2)) }
    }
    private func salad(_ i: Int) -> Line {
        let m = min(n, max(4, whole(0.24, least: 1)))
        if i < m {
            let k = along(i, m), wide = 112 - k * 52, y = h * 0.28 + k * h * 0.6, half = min(5, h * 0.24 / Double(m))
            return { u in ((u * 2 - 1) * wide, y + sin(u * .pi) * 4, half) }
        }
        let j = i - m, count = Double(n - m), p = (t * 0.85 + any(j + 7)).truncatingRemainder(dividingBy: 1), up = sin(p * .pi), x = (Double(j) - (count - 1) / 2) * 176 / count * (1 + 0.25 * up), y = h * 0.2 - up * h * (0.75 + 0.35 * any(j)), a = p * 5 + Double(j)
        return { u in (x + cos(a) * (u * 2 - 1) * 12, y + sin(a) * (u * 2 - 1) * 12, 0.8 + 6 * sin(.pi * u)) }
    }
    private func awning(_ i: Int) -> Line {
        if i == n - 1 { return straight(-126, -h + 5, 126, -h + 5, 4.6) }
        let m = max(0, n - 3)
        if i >= m { let x = i == m ? -112.0 : 112; return straight(x, -h + 12, x, h - 3, 4) }
        let late = Double(i) / Double(m) * 0.35, x = across(i, m, 121), long = h * 0.98 * out(part(t, late, late + 0.55)) * (i % 2 == 0 ? 1 : 0.8) + 3, half = min(6.6, 242 / Double(m) * 0.39), place = Double(i) * 0.5
        return { u in (x + sin(t * 5 - place) * 4 * u * u, -h + 14 + long * u, half * (1 + 0.1 * u)) }
    }
}

extension Outing {
    public var show: Show { .of(Kind.of(want)) }
}
