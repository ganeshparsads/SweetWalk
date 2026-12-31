import Foundation

/// A point on the flat map (Web Mercator): 0...1 across the whole world, x to the east, y down.
public struct Flat: Hashable, Sendable {
    public var x, y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    /// The flat map ends a little short of the poles, where it's as tall as it is wide, and past the date line it starts again.
    public init(_ dot: Dot) {
        let latitude = dot.latitude.isNaN ? 0 : min(85.0511, max(-85.0511, dot.latitude)), turn = dot.longitude.isFinite ? dot.longitude / 360 + 0.5 : 0.5
        self.init(x: turn - turn.rounded(.down), y: 0.5 - asinh(tan(latitude * .pi / 180)) / (2 * .pi))
    }
    public var dot: Dot { Dot(atan(sinh(.pi * (1 - 2 * y))) * 180 / .pi, x * 360 - 180) }
    /// How many meters it is once around the world there, by the same degree as `Dot`. The flat map stretches toward the poles, so it's less near them.
    var around: Double { 360 * 111_320 * cos(dot.latitude * .pi / 180) }
}

/// One square of the map, about a mile wide. Which squares were fetched is all a map service ever learns.
public struct Square: Hashable, Sendable {
    public static let zoom = 14
    private static let across = 1 << zoom
    public let x, y: Int
    /// Nil outside the world.
    public init?(x: Int, y: Int) {
        guard (0..<Self.across).contains(x), (0..<Self.across).contains(y) else { return nil }
        self.x = x; self.y = y
    }
    public init(containing dot: Dot) {
        let flat = Flat(dot)
        func index(_ part: Double) -> Int { min(Self.across - 1, max(0, Int(part * Double(Self.across)))) }
        x = index(flat.x); y = index(flat.y)
    }

    /// The squares that cover everything within `margin` meters of these dots, most useful first, never more than `most`.
    /// A square that only the corner of a box would touch isn't one of them, so the service hears about fewer places.
    public static func covering(_ dots: [Dot], margin: Double, atMost most: Int = 9) -> [Square] {
        // Nobody goes past 20 km and back, and the nearest squares to a dot are never more than this many away.
        let margin = min(max(1, margin), 20_000), most = max(0, most), farthest = Int(Double(most).squareRoot().rounded(.up))
        var use: [Square: Double] = [:]
        for dot in dots where dot.latitude.isFinite && dot.longitude.isFinite && abs(dot.latitude) <= 85 {
            let flat = Flat(dot), home = Square(containing: dot), reach = margin / flat.around
            let rings = min(farthest, Int((reach / side).rounded(.up)))
            for y in home.y - rings...home.y + rings {
                for x in home.x - rings...home.x + rings {
                    let left = Double(x) * side - flat.x, top = Double(y) * side - flat.y
                    let away = hypot(max(0, left, -left - side), max(0, top, -top - side)) / reach
                    // Past the date line, the next square is back at the start.
                    if away < 1, let square = Square(x: (x + across) % across, y: y) { use[square, default: 0] += 1 - away }
                }
            }
        }
        return use.sorted { a, b in a.value == b.value ? (a.key.y, a.key.x) < (b.key.y, b.key.x) : a.value > b.value }.prefix(most).map(\.key)
    }

    /// The north west corner.
    public var corner: Flat { Flat(x: Double(x) * Self.side, y: Double(y) * Self.side) }
    /// How wide a square is, in `Flat` units.
    public static var side: Double { 1 / Double(across) }
    /// A safe file name.
    public var key: String { "\(Self.zoom)-\(x)-\(y)" }
}

extension Square: Codable {
    private enum Keys: CodingKey { case x, y }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let square = Square(x: try c.decode(Int.self, forKey: .x), y: try c.decode(Int.self, forKey: .y)) else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not in the world")) }
        self = square
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(x, forKey: .x); try c.encode(y, forKey: .y)
    }
}
