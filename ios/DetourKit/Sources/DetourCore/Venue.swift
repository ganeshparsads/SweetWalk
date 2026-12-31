import Foundation

/// The kinds of place a map really knows. Whatever somebody types to do is done at one of these, and a model can only pick from them, so nobody is sent to "a shaded area and a glance".
/// Each is found in at least four of five US cities: `docs/joys.json` has the counts, and a test fails when one of these isn't in it.
public enum Venue: String, Codable, CaseIterable, Sendable {
    case park, playground, trail, communityGarden, marina, dogPark, landmark, statue, campus
    case ballField, tennisCourt, soccerField, golfCourse, stadium
    case museum, historyMuseum, childrensMuseum, gallery, library, bookshop, comicShop, recordShop, musicShop
    case musicVenue, theater, comedyClub, cinema, church, communityCenter, escapeRoom, arcade
    case gym, climbingGym, yogaStudio, danceStudio, pool, iceRink, martialArts, spa, skateShop, bikeShop
    case cafe, teaHouse, bakery, iceCreamShop, chocolateShop, restaurant, foodHall, foodTruck, deli, brewery, pub, sportsBar, wineShop
    case groceryStore, farmersMarket, market, antiqueShop, vintageShop, florist, plantShop, artShop, potteryStudio, hardwareStore, postOffice

    /// What it's picked by, where that is, and what a map gets asked, which stays in English.
    private var said: (name: String, there: String, search: String) {
        switch self {
        case .park: ("a park", "at a park", "park")
        case .playground: ("a playground", "at a playground", "playground")
        case .trail: ("a trail", "on a trail", "trail")
        case .communityGarden: ("a community garden", "in a community garden", "community garden")
        case .marina: ("a marina", "at a marina", "marina")
        case .dogPark: ("a dog park", "at a dog park", "dog park")
        case .landmark: ("a landmark", "at a landmark", "landmark")
        case .statue: ("a statue", "by a statue", "statue")
        case .campus: ("a college campus", "on a college campus", "university")
        case .ballField: ("a ball field", "at a ball field", "baseball field")
        case .tennisCourt: ("a tennis court", "at a tennis court", "tennis")
        case .soccerField: ("a soccer field", "at a soccer field", "soccer")
        case .golfCourse: ("a golf course", "on a golf course", "golf course")
        case .stadium: ("a stadium", "at a stadium", "stadium")
        case .museum: ("a museum", "at a museum", "museum")
        case .historyMuseum: ("a history museum", "at a history museum", "history museum")
        case .childrensMuseum: ("a children's museum", "at a children's museum", "children's museum")
        case .gallery: ("an art gallery", "at an art gallery", "art gallery")
        case .library: ("a library", "at a library", "public library")
        case .bookshop: ("a bookshop", "in a bookshop", "bookstore")
        case .comicShop: ("a comic shop", "in a comic shop", "comic shop")
        case .recordShop: ("a record shop", "in a record shop", "record store")
        case .musicShop: ("a music shop", "in a music shop", "musical instruments")
        case .musicVenue: ("a music venue", "at a music venue", "music venue")
        case .theater: ("a theater", "at a theater", "theater")
        case .comedyClub: ("a comedy club", "at a comedy club", "comedy club")
        case .cinema: ("a movie theater", "at a movie theater", "movie theater")
        case .church: ("a church", "in a church", "church")
        case .communityCenter: ("a community center", "at a community center", "community center")
        case .escapeRoom: ("an escape room", "in an escape room", "escape room")
        case .arcade: ("an arcade", "at an arcade", "arcade")
        case .gym: ("a gym", "at a gym", "gym")
        case .climbingGym: ("a climbing gym", "at a climbing gym", "climbing gym")
        case .yogaStudio: ("a yoga studio", "at a yoga studio", "yoga studio")
        case .danceStudio: ("a dance studio", "at a dance studio", "dance studio")
        case .pool: ("a swimming pool", "at a swimming pool", "aquatic center")
        case .iceRink: ("an ice rink", "at an ice rink", "ice rink")
        case .martialArts: ("a martial arts studio", "at a martial arts studio", "martial arts studio")
        case .spa: ("a spa", "at a spa", "spa")
        case .skateShop: ("a skate shop", "in a skate shop", "skate shop")
        case .bikeShop: ("a bike shop", "in a bike shop", "bike shop")
        case .cafe: ("a café", "at a café", "cafe")
        case .teaHouse: ("a tea house", "at a tea house", "tea house")
        case .bakery: ("a bakery", "at a bakery", "bakery")
        case .iceCreamShop: ("an ice cream shop", "at an ice cream shop", "ice cream shop")
        case .chocolateShop: ("a chocolate shop", "in a chocolate shop", "chocolate shop")
        case .restaurant: ("a restaurant", "at a restaurant", "restaurant")
        case .foodHall: ("a food hall", "in a food hall", "food hall")
        case .foodTruck: ("a food truck", "at a food truck", "food truck")
        case .deli: ("a deli", "at a deli", "deli")
        case .brewery: ("a brewery", "at a brewery", "brewery")
        case .pub: ("a pub", "in a pub", "pub")
        case .sportsBar: ("a sports bar", "in a sports bar", "sports bar")
        case .wineShop: ("a wine shop", "in a wine shop", "wine shop")
        case .groceryStore: ("a grocery store", "at a grocery store", "grocery store")
        case .farmersMarket: ("a farmers market", "at a farmers market", "farmers market")
        case .market: ("a market", "at a market", "market")
        case .antiqueShop: ("an antique shop", "in an antique shop", "antique shop")
        case .vintageShop: ("a vintage clothes shop", "in a vintage clothes shop", "vintage clothing store")
        case .florist: ("a flower shop", "in a flower shop", "florist")
        case .plantShop: ("a plant shop", "in a plant shop", "plant nursery")
        case .artShop: ("an art supply shop", "in an art supply shop", "art supply store")
        case .potteryStudio: ("a pottery studio", "at a pottery studio", "pottery")
        case .hardwareStore: ("a hardware store", "at a hardware store", "hardware store")
        case .postOffice: ("a post office", "at a post office", "post office")
        }
    }
    /// "a park". A model picks by these, always in English.
    public var name: String { said.name }
    /// The same in the language someone picked.
    public var words: String { say(kept: said.name) }
    /// Where something they typed happens: "at a park", "by a statue".
    public var there: String { say(kept: said.there) }
    static var allThere: [String] { allCases.map(\.said.there) }
    public var search: String { said.search }
    public var kind: Joy.Kind { Joy.Kind(there, search) }

    /// Somewhere to eat or drink something.
    public var isFood: Bool { Self.toEat.contains(self) }
    private static let toEat: Set<Venue> = [.cafe, .teaHouse, .bakery, .iceCreamShop, .chocolateShop, .restaurant, .foodHall, .foodTruck, .deli]
    /// The ones that could have something to eat or drink, for food nobody thought of.
    public static let withFood: [Venue] = allCases.filter { $0.isFood || [.brewery, .pub, .sportsBar, .wineShop, .groceryStore, .farmersMarket, .market].contains($0) }

    // MARK: Finding one

    /// The one with this name or this search, if it's on the list.
    public init?(named name: String) { guard let it = Self.allCases.first(where: { $0.name == name }) else { return nil }; self = it }
    public init?(search: String) { guard let it = Self.allCases.first(where: { $0.search == search }) else { return nil }; self = it }
    /// The one these words are for, in any language the app speaks. "The library" and "a quiet library" are both a library.
    init?(called words: String) { let gist = Gist(words); guard let it = Self.called[gist.whole] ?? Self.called[gist.key] else { return nil }; self = it }
    private static let called: [String: Venue] = Dictionary(allCases.flatMap { venue in venue.names.map { (Gist($0).whole, venue) } }) { a, _ in a }
    /// Everything it goes by. "Tennis" finds a court on a map, and it's something people do.
    var names: [String] { Tongue.names(of: said.name) + ([.tennisCourt, .soccerField, .potteryStudio, .musicShop].contains(self) ? [] : [said.search]) }

    // MARK: Asking a model

    /// Between programs it goes by what a map gets asked, which is the same for everybody and never changes.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        guard let it = Self(search: try c.decode(String.self)) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not on the list") }
        self = it
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(search) }

    /// The most places something typed opens into.
    public static let most = 3
    /// What's left of a model's answer: the ones on the list, once each, and no more than there's room for. Its own words never get any further than this.
    public static func picked(from answer: [String]) -> [Venue] {
        Array(answer.compactMap { Venue(named: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }.prefix(most))
    }
    /// How a phone's own model is asked. The answer's shape is a list of these names, so it can't write one of its own.
    public static let says = "You help somebody go for a walk. They say what they like to do, and you pick the kinds of place, out of the ones you're given, where they could do it, watch it, or find things for it. The best one goes first. Leave out a place that has nothing to do with it."
    public static func ask(_ words: String) -> String { "What they like: \(words)" }
}
