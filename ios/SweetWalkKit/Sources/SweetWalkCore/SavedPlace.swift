import Foundation

/// A particular place someone wants to get to one day: a bakery they've heard of, a garden across town.
/// Unlike what's on the list, which is a kind of thing anywhere will do for, a wish is one place on the map.
/// It stays on the phone with everything else, and "Erase everything" takes it too.
public struct SavedPlace: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var latitude, longitude: Double
    public var added: Date
    /// Its own website and its address, as the map lists them. The first says when it's open, and the second tells two shops of one name apart.
    public var site, address: String?
    /// Tidies the name the way a want is tidied. Nil when nothing is left, or the place isn't on the map.
    public init?(_ name: String, latitude: Double, longitude: Double, added: Date, id: UUID = UUID()) {
        let tidy = name.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .,;:!?"))
        guard tidy.contains(where: { $0.isLetter || $0.isNumber }), latitude.isFinite, longitude.isFinite, abs(latitude) <= 85, abs(longitude) <= 180 else { return nil }
        self.id = id; self.name = String(tidy.prefix(60)); self.latitude = latitude; self.longitude = longitude; self.added = added
    }
    /// Made from a place the map found, so it has the same name and position as that place.
    public init(_ spot: Spot, added: Date, id: UUID = UUID()) {
        self.id = id; name = spot.name; latitude = spot.latitude; longitude = spot.longitude; self.added = added; site = spot.site; address = spot.address
    }
    public var at: Dot { Dot(latitude, longitude) }
    /// The same name as a `Spot` here gets, so going there ticks it off and "somewhere new" counts it until then.
    public var key: String { Spot(name: name, latitude: latitude, longitude: longitude, minutes: 0).key }
    /// Two wishes are the same place when they have the same name and are within a short walk of each other.
    func isSame(as other: SavedPlace) -> Bool { isThere(other.name, other.at) }
    func isThere(_ called: String, _ there: Dot) -> Bool { name.caseInsensitiveCompare(called) == .orderedSame && at.meters(to: there) < SavedPlace.samePlace }
    func isThere(_ spot: Spot) -> Bool { isThere(spot.name, spot.at) }
    /// The same, for what a spot goes by in here.
    func isThere(key: String) -> Bool { key.lastIndex(of: "@").flatMap { mark in Stall.dot(in: key).map { isThere(String(key[..<mark]), $0) } } ?? false }
    /// A map can put the same shop a few doors apart from one search to the next.
    static let samePlace = 150.0

    /// What a look has it as: one place, by its own name, with the number it has on this list.
    public var want: Want? {
        guard var want = Want(name, .place, id: id) else { return nil }
        let words = want.words; want.search = words; return want
    }
    var there: Somewhere { Somewhere(name, at, site: site, address: address) }
    /// What to type into a map for a place somebody has named. Nil when there's nothing in it to look for.
    public static func lookup(_ typed: String) -> Lookup? { Whereabouts.tidy(typed).map { Lookup(query: $0, isNamed: true) } }
}

extension Stall {
    /// As long as the wishlist can be, the same as the list.
    public static let longestWishlist = 40

    /// Adds it, unless it's there already or the wishlist is full.
    @discardableResult public mutating func save(_ wish: SavedPlace) -> Bool {
        guard wishes.count < Self.longestWishlist, !wishes.contains(where: { $0.isSame(as: wish) }) else { return false }
        wishes.append(wish); return true
    }
    /// What was learned about it goes too, the way it does for anything else that's taken off.
    public mutating func unwish(_ id: UUID) { wishes.removeAll { $0.id == id }; forget("want/\(id)") }

    /// Whether they've been there with Sweet Walk.
    public func hasBeen(to wish: SavedPlace) -> Bool { been.contains(wish.key) || crate.contains { $0.spot.map { been.contains($0.key) && wish.isThere($0) } ?? false } }
    /// The wishes still to go to, oldest first, and the ones they've been to.
    public var wishesToGo: [SavedPlace] { wishes.filter { !hasBeen(to: $0) } }
    public var wishesDone: [SavedPlace] { wishes.filter { hasBeen(to: $0) } }

    /// Wishes still to go to that a walk or a ride of at most `minutes` one way could reach from here, nearest first.
    /// It goes by the same straight line `Reach` uses before asking the map, so the map still has the last word on the way there.
    public func wishes(near here: Dot, within minutes: Int, _ way: Way = .foot) -> [SavedPlace] {
        let most = Reach.meters(in: minutes, way)
        return wishesToGo.map { ($0, here.meters(to: $0.at)) }.filter { $0.1 <= most }.sorted { $0.1 < $1.1 }.map(\.0)
    }

    // MARK: When it comes first

    /// How many of them one look asks the way to.
    static let mostWishes = 2
    /// Whether this is somewhere on the wish list that they haven't been to yet.
    func isWished(_ spot: Spot) -> Bool { wishesToGo.contains { $0.isThere(spot) } }
    /// Whether it's one of theirs, been there or not. A picture of a walk doesn't name one until they say so.
    func isSaved(_ spot: Spot) -> Bool { wishes.contains { $0.isThere(spot) } }
    /// They've a walk there already, so for another one the next place on the list has its turn.
    private func isPlanned(_ place: SavedPlace) -> Bool { plans.contains { place.isThere($0.spot) } }
    /// The nearest ones that could be within their limit, for what's being looked for now. Whoever asked for something by name gets one only if it's called something like that, and whoever wants to see somebody gets none.
    func wishesToLookFor(from here: Dot) -> [SavedPlace] {
        let limits = limits, up = owed?.things ?? [], near = wishes(near: here, within: limits.longestWalk, limits.pay.ways.last ?? .foot).filter { place in !up.contains(place.id) && !isPlanned(place) && !offLimits.contains { $0 == place.key || place.isThere(key: $0) } }
        guard let want = ask?.want else { return Array(near.prefix(Self.mostWishes)) }
        guard want.kind != .person else { return [] }
        let asked = Kind.of(want)
        func suits(_ place: SavedPlace) -> Bool { Kind.named(in: place.name).map { $0 != .somewhere && $0 == asked || $0.isFood && asked == .somethingToEat } ?? false }
        return Array(near.filter(suits).prefix(Self.mostWishes))
    }
    /// Those of these that are on the wish list. A place they keep saying no to doesn't come first any more. Nil when there's none.
    func wished(_ options: [Outing]) -> [Outing]? {
        let refused = Set(goesBy.strong.filter { !$0.isUp }.map(\.id)), next = wishesToGo.filter { !isPlanned($0) }, all = options.filter { o in next.contains { $0.isThere(o.spot) } && !refused.contains("want/\(o.want.id)") }
        return all.isEmpty ? nil : all
    }
}
