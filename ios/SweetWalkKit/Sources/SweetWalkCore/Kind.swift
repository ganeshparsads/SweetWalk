import Foundation

/// A kind of place, in words that are the same for everybody. It's all that's ever said about a want to whoever helps choose.
/// The words are the ones in `shared/note.json`, and a test compares them. Nothing typed can become one: it's looked up in the list below, and what isn't there is just something to eat, or somewhere.
public enum Kind: String, Codable, CaseIterable, Sendable {
    case somethingToEat = "something to eat", bakery, coffee, tea, breakfast, sandwiches, soup, noodles, dumplings, pizza, tacos, burgers, sushi, curry, salad, iceCream = "ice cream", chocolate, groceries, farmersMarket = "farmers market"
    case somewhere, park, garden, trail, water, view, beach, playground, dogPark = "dog park"
    case climbing, yoga, dancing, swimming, skating, ballGames = "ball games", liveMusic = "live music", movies, theater, art, museum, library, bookshop, recordShop = "record shop", plantShop = "plant shop", flowers, pottery, arcade, shop, market
    case seeingSomeone = "seeing someone"

    /// Things to eat, and shops that sell them.
    public var isFood: Bool {
        switch self {
        case .somethingToEat, .bakery, .coffee, .tea, .breakfast, .sandwiches, .soup, .noodles, .dumplings, .pizza, .tacos, .burgers, .sushi, .curry, .salad, .iceCream, .chocolate, .groceries, .farmersMarket: true
        default: false
        }
    }

    /// What somebody there may have to keep for them: a table where people sit down to eat, and a spot in a class or at a show. Nobody keeps anything at a counter, in a shop or out in the open, so nobody's told to call there.
    public var keeps: RunnerNews.Link.To? {
        switch self {
        case .somethingToEat, .breakfast, .sandwiches, .soup, .noodles, .dumplings, .pizza, .tacos, .burgers, .sushi, .curry, .salad: .table
        case .climbing, .yoga, .dancing, .liveMusic, .theater, .pottery: .spot
        default: nil
        }
    }
    /// Whether nobody takes part there without a place or a ticket: in a class, on a court, at a show, in a museum. Into everything else one just walks, and what there is to sign up for there is something besides it.
    public var takesASpot: Bool {
        switch self { case .climbing, .yoga, .dancing, .pottery, .swimming, .skating, .ballGames, .arcade, .liveMusic, .movies, .theater, .museum: true; default: false }
    }
    /// Whether the other one only goes with this and isn't it. A trail to warm up on is no climbing, a record shop is no band, and a florist is no garden.
    func isMore(than other: Kind) -> Bool { self == .garden ? [.plantShop, .flowers].contains(other) : takesASpot && !other.takesASpot }

    // MARK: Which kind something is

    /// What somebody would call each kind. The longest one that fits wins, so a dog park isn't just a park, and a hot dog is no dog.
    private static let called: [Kind: [String]] = [
        .somethingToEat: ["food", "meal", "snack", "lunch", "dinner", "supper", "dessert", "restaurant", "food hall", "food truck", "diner", "bistro", "seafood", "fish", "oyster", "lobster", "shrimp", "crab", "steak", "barbecue", "bbq", "fried chicken", "chicken wing", "fries", "nacho", "enchilada", "empanada", "arepa", "pupusa", "tapas", "paella", "falafel",
            "kebab", "shawarma", "gyro", "hummus", "mac and cheese", "spring roll", "egg roll", "hot pot", "hotpot", "pretzel", "popcorn", "churro", "macaron", "cheesecake", "pudding", "drink", "juice", "smoothie", "lemonade", "milkshake", "cider", "beer", "wine", "cocktail", "mocktail", "whiskey", "sake", "brewery", "pub", "sports bar"],
        .somewhere: ["gym", "community center", "landmark", "statue", "university", "college campus", "church", "mosque", "synagogue", "temple", "distillery", "martial arts", "martial arts studio"],
        .bakery: ["bakery", "bread", "sourdough", "baguette", "bagel", "croissant", "pastry", "cake", "cupcake", "cookie", "pie", "tart", "bun", "cinnamon roll", "doughnut", "donut", "muffin", "scone"],
        .coffee: ["coffee", "cafe", "espresso", "latte", "cappuccino", "cortado", "flat white", "cold brew"],
        .tea: ["tea", "bubble tea", "boba", "matcha", "chai", "tea house"],
        .breakfast: ["breakfast", "brunch", "pancake", "waffle", "eggs benedict"],
        .sandwiches: ["sandwich", "deli", "banh mi", "panini", "sub", "bagel sandwich"],
        .soup: ["soup", "chowder", "bisque"],
        .noodles: ["noodle", "ramen", "pho", "udon", "soba", "pad thai", "noodle soup"],
        .dumplings: ["dumpling", "wonton", "gyoza", "pierogi", "momo", "dim sum", "bao", "potsticker", "soup dumpling"],
        .pizza: ["pizza", "pizzeria", "calzone"],
        .tacos: ["taco", "taqueria", "burrito", "quesadilla", "tamale"],
        .burgers: ["burger", "hamburger", "cheeseburger", "hot dog"],
        .sushi: ["sushi", "poke", "sashimi"],
        .curry: ["curry", "tikka masala", "biryani", "dal"],
        .salad: ["salad"],
        .iceCream: ["ice cream", "gelato", "sorbet", "frozen yogurt", "soft serve", "snow cone", "shaved ice", "ice cream sandwich"],
        .chocolate: ["chocolate", "truffle", "candy", "fudge"],
        .groceries: ["grocery", "grocery store", "supermarket"],
        .farmersMarket: ["farmers market", "farm stand"],
        .park: ["park", "picnic", "patch of grass", "park bench"],
        .garden: ["garden", "arboretum", "botanical garden", "conservatory", "greenhouse"],
        .trail: ["trail", "hike", "hiking", "greenway", "path", "woods", "forest"],
        .water: ["water", "waterfront", "river", "lake", "pond", "creek", "canal", "marina", "harbor", "pier", "boat", "fountain", "waterfall"],
        .view: ["view", "viewpoint", "overlook", "lookout", "sunset", "sunrise", "rooftop"],
        .beach: ["beach"],
        .playground: ["playground"],
        .dogPark: ["dog park", "dog", "dog run"],
        .climbing: ["climbing", "bouldering", "climbing wall", "climbing gym"],
        .yoga: ["yoga", "pilates"],
        .dancing: ["dancing", "dance", "ballet", "swing dancing"],
        .swimming: ["swimming", "swim", "swimming pool", "aquatic center"],
        .skating: ["skating", "ice rink", "roller rink", "skatepark", "skate park"],
        .ballGames: ["tennis", "soccer", "basketball", "baseball", "softball", "volleyball", "pickleball", "golf", "ball game", "ball court", "stadium"],
        .liveMusic: ["live music", "live music venue", "concert", "concert hall", "jazz", "gig", "band", "open mic", "small stage", "music venue"],
        .movies: ["movie", "cinema", "film", "movie theater"],
        .theater: ["theater", "theatre", "opera", "comedy club", "improv", "musical"],
        .art: ["art", "gallery", "mural", "street art", "painting", "sculpture", "art gallery", "art museum"],
        .museum: ["museum", "exhibit", "exhibition", "planetarium", "aquarium"],
        .library: ["library", "library chair", "public library"],
        .bookshop: ["book", "bookshop", "bookstore", "book shop", "book store", "comic", "comic shop"],
        .recordShop: ["vinyl", "record shop", "record store", "vinyl record"],
        .plantShop: ["plant", "nursery", "plant shop", "plant store", "plant nursery", "garden center"],
        .flowers: ["flower", "florist", "bouquet", "flower shop", "tulip"],
        .pottery: ["pottery", "ceramics", "potter", "kiln", "ceramics shop"],
        .arcade: ["arcade", "pinball", "escape room", "bowling", "game", "board game"],
        .shop: ["shop", "store", "thrift", "antique", "vintage", "skate shop", "yarn", "stationery", "mall", "wine shop", "musical instrument", "art supply store", "post office"],
        .market: ["market", "flea market", "bazaar", "street fair"],
        .seeingSomeone: [],
    ]
    private static let phrases: [[String]: Kind] = Dictionary(called.flatMap { kind, all in all.map { (plain($0), kind) } }) { a, _ in a }
    private static let longest = phrases.keys.map(\.count).max() ?? 1

    /// Lowercase words without accents, each cut down the way a plural is. "Movies" and "movie" both end up as "movy", which is all that matters.
    private static func plain(_ words: String) -> [String] { Fit.words(words).map(single) }
    /// The same for something a person typed, in whichever language they use the app.
    private static func said(_ words: String) -> [String] { Fit.words(words).flatMap { Tongue.inEnglish($0).split(separator: " ") }.map { single(String($0)) } }
    private static func single(_ word: String) -> String {
        for (end, keep) in [("ies", "y"), ("ie", "y"), ("ches", "ch"), ("shes", "sh"), ("sses", "ss")] where word.count > max(4, end.count + 1) && word.hasSuffix(end) { return word.dropLast(end.count) + keep }
        return word.count > 3 && word.hasSuffix("s") && !word.hasSuffix("ss") ? String(word.dropLast()) : word
    }
    /// The kind some words are about, or nil if none of them is on the list. The first of the longest ones counts.
    static func named(in words: String) -> Kind? { match(in: words)?.kind }
    /// The same, with the words that say nothing about which kind it is.
    static func match(in words: String) -> (kind: Kind, rest: [String])? {
        let said = said(words)
        for size in stride(from: min(longest, said.count), to: 0, by: -1) { for i in 0...(said.count - size) { if let kind = phrases[Array(said[i..<(i + size)])] { return (kind, Array(said[..<i] + said[(i + size)...])) } } }
        return nil
    }
    /// The words of a name that say which one it is and not what kind: "heron" in "Heron Park".
    static func besides(_ name: String) -> [String] { (match(in: name)?.rest ?? said(name)).filter { !Gist.small.contains($0) && !Gist.light.contains($0) } }

    public static func of(_ want: Want) -> Kind {
        guard want.kind != .person else { return .seeingSomeone }
        if want.kind == .place, want.search == nil, Film.isNamed(in: want.words) { return .movies }
        // What a map gets asked says best what it is: lemons are groceries, and good bread is a bakery. Where a wish might lead says nothing about it until somebody has read it.
        let search = Lookup.known(for: want) ?? Lookup.asTyped(want), found = search.query == Lookup.groceryStore ? .groceries : named(in: search.query) ?? named(in: want.words)
        if want.kind == .food { return found.flatMap { $0.isFood ? $0 : nil } ?? .somethingToEat }
        return found ?? .somewhere
    }
    public static func of(_ joy: Joy) -> Kind { Film.isNamed(in: joy.words) ? .movies : named(in: Joy.inEnglish(joy.words)) ?? .somewhere }

    // MARK: When it makes sense

    /// From when to when it's worth being there on one of those days, in hours. It's a guess for places that don't say when they're open, and what a place says itself counts for more. Nil is any time.
    /// Most of it was counted on December 28, 2026, among 15,911 places in OpenStreetMap US's file that say their hours: of those that open at all that day, at least 85 in 100 are open at every one of these hours. Many who cook close between lunch and dinner. What's after "Too few to count" is still a guess.
    public func hours(on day: Day) -> [ClosedRange<Double>]? {
        switch self {
        case .somewhere, .seeingSomeone, .park, .trail, .water, .view, .beach, .dogPark, .playground: nil
        // Anything that has food, from a diner to a steakhouse, is never that sure. At these hours it's still three in four, and in the morning it's one.
        case .somethingToEat: [12...14, 17...20]
        case .bakery: [day == .weekday ? 8...14 : 9...14]
        case .coffee: [day == .sunday ? 10...15 : 9...15]
        case .tea: [12...17]
        // They're open until two. That's no time for breakfast.
        case .breakfast: [8...11.5]
        case .sandwiches: [11...16]
        case .noodles: day == .weekday ? [11...15, 16...20] : [12...20]
        case .sushi: switch day { case .weekday: [12...14, 17...21]; case .saturday: [17...21]; case .sunday: [16...21] }
        case .curry: switch day { case .weekday: [12...14, 17...20]; case .saturday: [12...15, 17...21]; case .sunday: [12...15, 17...20] }
        case .pizza: [day == .sunday ? 12...20 : 11...21]
        case .tacos: [11...21]
        case .burgers: [day == .sunday ? 11...20 : 11...21]
        case .iceCream: switch day { case .weekday: [14...21]; case .saturday: [13...21]; case .sunday: [13...20] }
        case .groceries: [9...19]
        case .library: [day == .sunday ? 13...17 : 10...17]
        case .museum: [day == .sunday ? 12...16 : 10...16]
        case .art: [12...16]
        // Too few record shops, chocolate shops and potters to count, and they're shops.
        case .bookshop, .shop, .recordShop, .chocolate, .pottery: [day == .sunday ? 12...17 : 11...17]
        // Too few to count.
        case .soup, .dumplings, .salad: [11...21]
        case .farmersMarket: [8...14]
        case .climbing: [9...22]
        case .yoga, .swimming: [7...20]
        case .dancing: [10...22]
        case .skating: [10...21]
        case .ballGames, .garden: [8...20]
        case .liveMusic: [16...23.5]
        case .movies, .arcade: [12...23]
        case .theater: [13...23]
        case .plantShop, .flowers: [9...18]
        case .market: [9...17]
        }
    }
    /// The days on which hours differ.
    public enum Day: CaseIterable, Sendable {
        case weekday, saturday, sunday
        init(_ date: Date, _ calendar: Calendar) { self = switch calendar.component(.weekday, from: date) { case 1: .sunday; case 7: .saturday; default: .weekday } }
    }
    /// After dark there's nothing to see there, even for somebody who doesn't mind the dark.
    public var needsLight: Bool {
        switch self { case .park, .garden, .trail, .water, .view, .beach, .playground, .dogPark, .ballGames: true; default: false }
    }
    /// Whether it's a sensible time to be there, from when they arrive until they turn back.
    /// `isOpen` is for when somebody says so. Then the rough hours don't matter any more, and the dark still does.
    public func makesSense(_ arrive: Date, _ calendar: Calendar, light: DateInterval?, isOpen: Bool = false) -> Bool { wrongHour(arrive, calendar, light: light, isOpen: isOpen) == nil }
    /// What's wrong with being there then, if something is.
    func wrongHour(_ arrive: Date, _ calendar: Calendar, light: DateInterval?, isOpen: Bool = false) -> Miss.Hurdle? {
        let leave = arrive + Outing.stay
        if needsLight, let light, arrive < light.start || leave > light.end { return .tooDark }
        guard !isOpen, let hours = hours(on: Day(arrive, calendar)) else { return nil }
        let c = calendar.dateComponents([.hour, .minute], from: arrive), at = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        func clock(_ hour: Double) -> Date { calendar.date(bySettingHour: Int(hour), minute: Int(hour * 60) % 60, second: 0, of: arrive) ?? arrive }
        if hours.contains(where: { $0.lowerBound <= at && at + Outing.stay / 3600 <= $0.upperBound }) { return nil }
        // Between lunch and dinner it's early for dinner.
        return hours.first { at < $0.lowerBound }.map { .tooEarly(clock($0.lowerBound)) } ?? .tooLate(clock(hours.last!.upperBound))
    }
}

extension Want {
    /// They named one place, like "the Grotto", or asked to go back to one. They know better than any list when it's open.
    var isOnePlace: Bool { Lookup.rules(for: self).isNamed || (joy == nil && kind == .place && search == words) }
    /// Or they typed what this place is called, in whatever letters: "lucky fold", or "lucky's" for Lucky's Corner. What's also a kind of thing says nothing about which, so "tacos" is no shop, and one plain word only is one when that's the whole name.
    func names(_ spot: Spot) -> Bool {
        guard joy == nil, kind != .person else { return false }
        let said = Gist.alone(words), typed = Gist.words(said), name = Gist.words(spot.name); guard !typed.isEmpty, name.starts(with: typed) else { return false }
        if typed == name, typed.count > 1 { return true }
        return SweetWalkCore.Kind.named(in: said) == nil && !Lookup.isFood(said) && (typed == name || typed.count > 1 || said.contains(where: "'\u{2019}".contains))
    }
    /// It's for somewhere that's open at this hour of the night: "24 hour diner", "something still open", "algo abierto". An open mic is something else.
    var isForLate: Bool {
        let late = #"\b(24 ?-?(h|hrs?|hours?|horas)|24/7|all[- ]night|late[- ]night|(still|something|anything|anywhere|somewhere|places?|is|are|que esté) open|open (late|now|right now|all night|at night|tonight|till|until|past|after)|abiert[oa]s?|toda la noche)\b"#
        return words.range(of: late, options: [.regularExpression, .caseInsensitive]) != nil && words.range(of: #"\bopen (mic|air|house|studio)"#, options: [.regularExpression, .caseInsensitive]) == nil
    }
}
extension Ask {
    /// They want something that's open, and they want it now or tonight.
    var isLate: Bool { ([.now, .soon, .tonight].contains(when) || when?.isTomorrow == false && (when?.earliest ?? 0) >= Planner.evening * 60) && want?.isForLate == true }
}
extension Outing { public var kind: Kind { Kind.of(want) } }
