import Foundation

/// A point on the map.
public struct Dot: Codable, Hashable, Sendable {
    public var latitude, longitude: Double
    public init(_ latitude: Double, _ longitude: Double) { self.latitude = latitude; self.longitude = longitude }

    /// Good to a few centimeters over the length of a walk.
    public func meters(to other: Dot) -> Double { let (x, y) = offset(to: other); return hypot(x, y) }
    /// Meters east and north.
    func offset(to other: Dot) -> (x: Double, y: Double) {
        let degree = 111_320.0, squeeze = cos((latitude + other.latitude) / 2 * .pi / 180)
        return ((other.longitude - longitude) * degree * squeeze, (other.latitude - latitude) * degree)
    }
}

/// The way somewhere, kept to as few points as still follow the streets.
public struct Trail: Hashable, Sendable {
    public let dots: [Dot]

    /// Nil unless it goes somewhere. No street ends up more than `give` meters from where it was.
    public init?(_ dots: [Dot], give: Double = 5) {
        let dots = dots.filter { $0.latitude.isFinite && $0.longitude.isFinite && abs($0.latitude) <= 85 && abs($0.longitude) <= 180 }
        guard let first = dots.first, dots.contains(where: { $0.meters(to: first) > 1 }) else { return nil }
        var keep: Set<Int> = [0, dots.count - 1], open = [(0, dots.count - 1)]
        while let (a, b) = open.popLast() {
            guard b - a > 1 else { continue }
            let far = (a + 1..<b).map { ($0, Self.distance(dots[$0], from: dots[a], to: dots[b])) }.max { $0.1 < $1.1 }!
            if far.1 > give { keep.insert(far.0); open += [(a, far.0), (far.0, b)] }
        }
        self.dots = keep.sorted().map { dots[$0] }
    }
    private static func distance(_ p: Dot, from a: Dot, to b: Dot) -> Double {
        let line = a.offset(to: b), point = a.offset(to: p), length = line.x * line.x + line.y * line.y
        let t = length > 0 ? min(1, max(0, (point.x * line.x + point.y * line.y) / length)) : 0
        return hypot(point.x - t * line.x, point.y - t * line.y)
    }

    public var meters: Double { zip(dots, dots.dropFirst()).reduce(0) { $0 + $1.0.meters(to: $1.1) } }

    /// The way in one piece for every minute, with the same gaps the price has, and never more than `gap` meters between two of them.
    /// A wiggle of less than `give` meters would only fold a wide mark over itself, so those are left out.
    public func minutes(_ count: Int, gap: Double, give: Double) -> [[Dot]] {
        let way = Trail(dots, give: give) ?? self
        var corners = [(dot: way.dots[0], after: 0.0)]
        for (a, b) in zip(way.dots, way.dots.dropFirst()) { corners.append((b, corners.last!.after + a.meters(to: b))) }
        let whole = corners.last!.after
        guard count > 0, whole > 0 else { return [] }
        let each = whole / Double(count), gap = min(each * 0.34, max(0, gap))
        func at(_ meters: Double) -> Dot {
            guard let next = corners.firstIndex(where: { $0.after >= meters }) else { return corners.last!.dot }
            guard next > 0 else { return corners[0].dot }
            let (a, b) = (corners[next - 1], corners[next]), t = (meters - a.after) / (b.after - a.after)
            return Dot(lerp(a.dot.latitude, b.dot.latitude, t), lerp(a.dot.longitude, b.dot.longitude, t))
        }
        return (0..<count).map { i in
            let from = Double(i) * each + gap / 2, to = Double(i + 1) * each - gap / 2
            return [at(from)] + corners.filter { $0.after > from && $0.after < to }.map(\.dot) + [at(to)]
        }
    }
}

/// Saved as one short list of numbers, to about a meter.
extension Trail: Codable {
    public init(from decoder: any Decoder) throws {
        let flat = try decoder.singleValueContainer().decode([Double].self)
        guard flat.count.isMultiple(of: 2), let trail = Trail(stride(from: 0, to: flat.count, by: 2).map { Dot(flat[$0], flat[$0 + 1]) }, give: 0) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a trail"))
        }
        self = trail
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(dots.flatMap { [$0.latitude, $0.longitude] }.map { ($0 * 100_000).rounded() / 100_000 })
    }
}
