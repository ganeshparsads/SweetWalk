import Foundation

// The restaurants around somebody that take orders through Square. The helper asks Square which ones there are, and the phone finds out which places on its own map they are.
// `shared/sellers.json` has all that's said about it, and both sides are held to that.

/// Asks which ones there are. The day and the area rounded to about a kilometer are all this says: not what somebody is after, and nothing about them.
public struct SellerAsk: Codable, Hashable, Sendable {
    public let day: PlaceCard.Day, area: String
    public init(day: PlaceCard.Day, area: String) { self.day = day; self.area = area }
    /// The phone only ever writes one, and this is what it's held to: a word too many, and it isn't one.
    public init(from decoder: any Decoder) throws {
        struct Told: Decodable { var day: PlaceCard.Day, area: String }
        let told = try Told(from: decoder), said = try decoder.container(keyedBy: RunnerAsk.Name.self).allKeys.map(\.stringValue)
        guard Set(said) == ["v", "do", "day", "area"], Dot.isArea(told.area) else { throw PlaceCard.Unreadable() }
        day = told.day; area = told.area
    }
}

/// What the helper answers. Whoever runs those restaurants typed most of it, so `sellers` looks at all of it once more, and what doesn't hold up is left out.
public struct SellerNews: Decodable, Sendable {
    fileprivate struct Row: Codable, Equatable, Sendable { var square: String, names: [String], address: String, sells: [String]?, shut: Bool? }
    private var sellers: [ForNow<Row>], more: Bool?
    /// Square was still being asked. The same ask a few seconds later can know more.
    var isMore: Bool { more == true }
    /// The closest first.
    var all: [Seller] { sellers.prefix(Seller.most).compactMap { $0.wrappedValue.flatMap(Seller.init) } }
}

/// One of those restaurants.
struct Seller: Hashable, Sendable {
    static let most = 25
    /// What the helper knows it by.
    let square: String
    /// What it goes by, one name or two: the one over the door, and the one of the company or the hall it's part of. Nobody says which is which.
    let names: [String], address: String
    /// What it has, as far as anybody knows.
    let sells: Set<Kind>
    /// It's closed on the day that was asked about.
    let isShut: Bool

    fileprivate init?(_ row: SellerNews.Row) {
        let names = row.names.compactMap { Backed.line($0, atMost: PlaceCard.Most.name) }
        guard Self.isWord(row.square), 1...2 ~= names.count, names.count == row.names.count, let address = Backed.line(row.address, atMost: 100), Street(address) != nil else { return nil }
        square = row.square; self.names = names; self.address = address; isShut = row.shut == true
        sells = Set((row.sells ?? []).prefix(12).compactMap(Kind.init(rawValue:)).filter(\.isFood))
    }
    static func isWord(_ text: String) -> Bool { text.wholeMatch(of: #/[A-Za-z0-9_\-]{16}/#) != nil }

    /// Whether it has what somebody is after, as far as that's known. For whoever just wants to eat, any place with a meal will do.
    func has(_ want: Want) -> Bool {
        let kind = Kind.of(want)
        return want.kind == .food && (sells.contains(kind) || kind == .somethingToEat && Craving(want)?.isDish != true && !sells.isDisjoint(with: Self.meals))
    }
    private static let meals: Set<Kind> = [.breakfast, .sandwiches, .soup, .noodles, .dumplings, .pizza, .tacos, .burgers, .sushi, .curry, .salad]
    /// What finds it on the map.
    var search: Lookup { Lookup(query: "\(names[0]), \(address)", foodOnly: true) }

    // MARK: Which place on the map it is

    /// How surely the map means this one: not at all, when it has another name or is somewhere else, or else by how much of the name is the same.
    enum Same: Int, Comparable { case partly = 1, wholly; static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue } }
    func isSame(as name: String, at address: String?) -> Same? {
        guard let there = address.flatMap(Street.init), let here = Street(self.address), here.isSame(as: there) else { return nil }
        return names.compactMap { Self.same($0, name) }.max()
    }
    /// "Lucky Fold" and "The Lucky Fold Restaurant" are wholly the same, and "Lucky Fold Dumplings" is that partly.
    private static func same(_ a: String, _ b: String) -> Same? {
        let a = telling(a), b = telling(b)
        guard !a.isEmpty, !b.isEmpty else { return nil }
        if a == b || a.joined() == b.joined() { return .wholly }
        return Set(a).isSubset(of: b) || Set(b).isSubset(of: a) ? .partly : nil
    }
    /// The words of a name that say which one it is. Where none of them does, it's all of them.
    private static func telling(_ name: String) -> [String] {
        let all = Street.words(name.replacing("&", with: " and ").replacing(#/['’]/#, with: "")), own = all.filter { !idle.contains($0) }
        return own.isEmpty ? all : own
    }
    private static let idle: Set<String> = ["the", "a", "an", "and", "of", "at", "restaurant", "restaurants", "restaurante", "cafe", "llc", "inc", "co", "company"]

    /// Which of these places take orders, by their keys, and what the helper knows each by. It's only sure when it can't be another one: a hall and a shop in it have the same address, and some go by both names.
    static func among(_ spots: [Spot], _ sellers: [Seller]) -> [String: String] {
        var places: [String: Spot] = [:]; for spot in spots { places[spot.key] = spot }
        let pairs = places.values.flatMap { spot in sellers.compactMap { one in one.isSame(as: spot.name, at: spot.address).map { (key: spot.key, square: one.square, how: $0) } } }
        var its: [String: String] = [:]
        for (key, some) in Dictionary(grouping: pairs, by: \.key) {
            let best = some.map(\.how).max(), first = some.filter { $0.how == best }
            guard first.count == 1, let one = first.first else { continue }
            let rivals = pairs.filter { $0.square == one.square && $0.key != key && $0.how >= one.how }
            if rivals.isEmpty { its[key] = one.square }
        }
        return its
    }
    /// The first few that have what somebody wants, the closest first and each want in turn.
    static func first(_ most: Int, of sellers: [Seller], for wants: [Want], today: Bool) -> [Seller] {
        let lines = wants.map { want in sellers.filter { $0.has(want) && !(today && $0.isShut) } }, turns = lines.map(\.count).max() ?? 0
        let all = (0..<turns).flatMap { n in lines.compactMap { $0.count > n ? $0[n] : nil } }
        return Array(all.reduce(into: [Seller]()) { some, one in if !some.contains(one) { some.append(one) } }.prefix(most))
    }
}

/// Where something is, as far as that tells two places apart: the number and the street. Square and the map each write that their own way, "12 W. Elm Street, Suite 2" and "12 West Elm St".
struct Street: Hashable, Sendable {
    private let numbers: ClosedRange<Int>, name: [String], type: String?, sides: Set<String>

    /// Nil without a number and a street. The map writes the town behind it, and sometimes the name of the building before it.
    init?(_ address: String) {
        let parts = address.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).replacing("#", with: " unit ") }
        guard let line = parts.first(where: { $0.firstMatch(of: Self.numbered) != nil }), let first = line.firstMatch(of: Self.numbered), let low = Int(first.1) else { return nil }
        // "1201-03" is short for 1201 to 1203.
        let end = first.2.map { String(first.1.dropLast(min($0.count, first.1.count))) + $0 }.flatMap { Int($0) } ?? low
        numbers = low...max(low, end)
        var words = Self.words(String(line[first.range.upperBound...]).replacing(#/^ *1\/2 /#, with: " ")).map { Self.short[$0] ?? $0 }
        // What comes after the street is a door inside.
        if let inside = words.indices.dropFirst().first(where: { Self.doors.contains(words[$0]) }) { words.removeSubrange(inside...) }
        var sides = Set<String>(), type: String?
        if words.count > 1, let last = words.last, Self.sides.contains(last) { sides.insert(last); words.removeLast() }
        if words.count > 1, let last = words.last, Self.types.contains(last) { type = last; words.removeLast() }
        if words.count > 1, let first = words.first, Self.sides.contains(first) { sides.insert(first); words.removeFirst() }
        guard !words.isEmpty else { return nil }
        name = words; self.sides = sides; self.type = type
    }
    /// "12 Elm St", "12-14 Elm St" and "12B Elm St". "2nd floor" is no house.
    private static var numbered: Regex<(Substring, Substring, Substring?)> { #/^([0-9]{1,6})(?:-([0-9]{1,6}))?[A-Za-z]?(?=[ ].*\p{L})/# }
    /// What one of them leaves out isn't held against the other. East and west of it, or a street and a lane, are two places.
    func isSame(as other: Street) -> Bool {
        numbers.overlaps(other.numbers) && name == other.name && (type == nil || other.type == nil || type == other.type) && (sides.isEmpty || other.sides.isEmpty || sides == other.sides)
    }

    /// Lowercase and without accents. A single letter can be all there is to the name of a street.
    static func words(_ text: String) -> [String] {
        text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { $0.properties.generalCategory != .nonspacingMark && $0 != "." }.split { !$0.properties.isAlphabetic && !("0"..."9").contains($0) }.map { String(String.UnicodeScalarView($0)) }
    }
    private static let sides: Set<String> = ["n", "s", "e", "w", "ne", "nw", "se", "sw"]
    private static let types: Set<String> = ["st", "ave", "blvd", "rd", "dr", "ln", "ct", "pl", "sq", "hwy", "pkwy", "ter", "cir", "trl", "way", "aly", "plz", "expy", "row", "walk"]
    private static let doors: Set<String> = ["ste", "unit", "apt", "fl", "bldg", "rm", "spc", "stall", "no"]
    private static let short: [String: String] = {
        let all = ["n": "north", "s": "south", "e": "east", "w": "west", "ne": "northeast", "nw": "northwest", "se": "southeast", "sw": "southwest", "st": "street saint str", "ave": "avenue av", "blvd": "boulevard", "rd": "road", "dr": "drive", "ln": "lane", "ct": "court", "pl": "place", "sq": "square",
                   "hwy": "highway", "pkwy": "parkway", "ter": "terrace", "cir": "circle", "trl": "trail", "aly": "alley", "plz": "plaza", "expy": "expressway", "ste": "suite", "fl": "floor", "bldg": "building", "rm": "room", "spc": "space",
                   "1st": "first", "2nd": "second", "3rd": "third", "4th": "fourth", "5th": "fifth", "6th": "sixth", "7th": "seventh", "8th": "eighth", "9th": "ninth", "10th": "tenth"]
        return Dictionary(uniqueKeysWithValues: all.flatMap { short, long in long.split(separator: " ").map { (String($0), short) } })
    }()
}

/// Something that can be had ready at one of them: which place that is there, and the thing by the name it has on its menu today.
public struct Sale: Codable, Hashable, Sendable {
    public var square, dish: String
    /// The helper asked on the card whether this app knows the page of an order there, and it does (`RunnerAsk.Trip`).
    var carts: Bool?
    /// What a yes names the place by.
    var shop: String { "square:\(square)" }
}
extension Outing {
    /// What they're after, if it's sold there with one tap: it has a price, and nobody has to choose anything about it first.
    var sale: Sale? {
        guard want.kind == .food, card?.takes == true, let square = spot.square, let dish, dish.cents != nil, dish.choose != true else { return nil }
        return Sale(square: square, dish: dish.name, carts: card?.carts)
    }
}
