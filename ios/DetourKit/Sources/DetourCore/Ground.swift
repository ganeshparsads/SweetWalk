import Foundation

/// What's worth a look on a square of the map, from OpenStreetMap. Nothing here is ever drawn: the map itself is Apple's.
public struct Ground: Equatable, Sendable {
    /// Something worth walking to. `kind` is OpenStreetMap's own word for it: "artwork", "basketball".
    public struct Thing: Hashable, Sendable {
        public var kind: String
        public var name: String?
        public var at: Dot
        public init(kind: String, name: String?, at: Dot) { self.kind = kind; self.name = name; self.at = at }
    }
    public var things: [Thing]
    /// Everything on the square that goes by a name, so a place can be looked up in here. See `same`.
    public var named: [Thing]
    public init(things: [Thing] = [], named: [Thing] = []) { self.things = things; self.named = named }

    public struct Damaged: Error { public init() {} }

    /// Throws on anything damaged. It can't be made to stop the app, whatever the bytes are: every step takes time and memory in proportion to the size of the file, which has a limit.
    public init(_ data: Data, on square: Square) throws {
        let corner = square.corner
        var parks: [[Flat]] = [], found: [(Thing, Flat)] = [], known: [(Thing, Flat)] = []
        func thing(_ kind: String, _ feature: Tile.Feature) throws -> (Thing, Flat)? {
            try feature.parts().first?.first.map { at in (Thing(kind: kind, name: feature.said["name"], at: Flat(x: corner.x + at.x * Square.side, y: corner.y + at.y * Square.side).dot), at) }
        }
        func note(_ kind: String, _ feature: Tile.Feature) throws { if let one = try thing(kind, feature) { found.append(one) } }
        try Tile.read(data, layers: ["landcover", "landuse", "poi", "water_name"]) { layer, feature in
            let said = feature.said, kind = said["subclass"] ?? said["class"] ?? ""
            if layer == "poi", feature.shape == .point, said["name"] != nil, let one = try thing(kind, feature) { known.append(one) }
            switch (layer, feature.shape) {
            case ("landcover", .area) where ["grass", "wood", "wetland"].contains(said["class"]) && ["park", "recreation_ground", "playground"].contains(kind), ("landuse", .area) where kind == "playground":
                parks += try feature.parts()
            case ("poi", .point) where said["indoor"] != "1" && ["0", nil].contains(said["level"]):
                // "baseball;softball" is one field for both.
                if let kind = kind.split(separator: ";").map(String.init).first(where: { Sights.worth[$0] != nil }) { try note(kind, feature) }
            // This map only has the fountains that are big enough to be water, among the lakes.
            case ("water_name", .point) where said["name"]?.contains("Fountain") ?? false: try note("fountain", feature)
            default: break
            }
        }
        // Squares repeat a little of their neighbors, so a thing belongs to the square it's in. And the map doesn't say who a court is for,
        // so only the ones in a public park are worth mentioning: the rest could be behind a club, a school or somebody's house.
        func isHere(_ one: (Thing, Flat)) -> Bool { (0..<1).contains(one.1.x) && (0..<1).contains(one.1.y) }
        named = known.filter(isHere).prefix(5000).map(\.0)
        let here = found.filter(isHere).prefix(1000), open = parks.reduce(0) { $0 + $1.count } <= 10_000 ? parks : []
        things = here.filter { thing, at in Sights.worth[thing.kind]?.kind != .play || Self.isInside(at, open) }.map(\.0)
    }
    /// Whether a point is inside, by how many edges lie to one side of it.
    private static func isInside(_ p: Flat, _ rings: [[Flat]]) -> Bool {
        var odd = false
        for ring in rings {
            guard var a = ring.last else { continue }
            for b in ring {
                if (a.y > p.y) != (b.y > p.y), p.x < a.x + (b.x - a.x) * (p.y - a.y) / (b.y - a.y) { odd.toggle() }
                a = b
            }
        }
        return odd
    }

    /// The current address of the squares, read from the service's own description of itself. It has a date in it, and changes every week.
    public static func address(from tileJSON: Data) throws -> String {
        struct Description: Decodable { var tiles: [String] }
        guard let address = try JSONDecoder().decode(Description.self, from: tileJSON).tiles.first, url(address, Square(containing: Dot(0, 0))) != nil else { throw Damaged() }
        return address
    }
    /// The address comes from outside, so it's only followed over https, and only to the service we know.
    public static func url(_ address: String, _ square: Square) -> URL? {
        var filled = address
        for (mark, number) in [("{z}", Square.zoom), ("{x}", square.x), ("{y}", square.y)] {
            guard filled.contains(mark) else { return nil }
            filled = filled.replacingOccurrences(of: mark, with: String(number))
        }
        guard !filled.contains("{"), let parts = URLComponents(string: filled), parts.scheme == "https", parts.host == "tiles.openfreemap.org" else { return nil }
        guard parts.user == nil, parts.password == nil, parts.port == nil, parts.query == nil, parts.fragment == nil else { return nil }
        return parts.url
    }
}
