import Foundation

/// What would do instead, when there's none of what somebody asked for around. It's something they'd go out for in place of the same habit, so nothing to eat ever leads to a place, or the other way round.
extension Kind {
    /// The closest to it first. Only kinds that a map finds nearly everywhere are in here.
    public var family: [Kind] {
        switch self {
        case .somethingToEat: [.sandwiches, .noodles, .pizza, .bakery]
        case .dumplings: [.noodles, .soup, .sushi, .curry]
        case .noodles: [.dumplings, .soup, .sushi, .curry]
        case .soup: [.noodles, .sandwiches, .curry, .bakery]
        case .sushi: [.noodles, .dumplings, .soup, .curry]
        case .curry: [.noodles, .soup, .dumplings, .tacos]
        case .pizza: [.tacos, .burgers, .sandwiches, .noodles]
        case .tacos: [.burgers, .sandwiches, .pizza, .curry]
        case .burgers: [.sandwiches, .tacos, .pizza]
        case .sandwiches: [.bakery, .soup, .burgers, .tacos]
        case .salad: [.soup, .sandwiches, .sushi]
        case .breakfast: [.bakery, .coffee, .sandwiches]
        case .bakery: [.coffee, .breakfast, .sandwiches]
        case .coffee: [.tea, .bakery, .breakfast]
        case .tea: [.coffee, .bakery, .chocolate]
        case .iceCream: [.chocolate, .bakery, .coffee]
        case .chocolate: [.iceCream, .bakery, .coffee]
        case .groceries, .farmersMarket: self == .groceries ? [.bakery, .sandwiches] : [.groceries, .bakery]

        case .somewhere: [.park, .bookshop, .museum, .garden]
        case .park: [.garden, .trail, .water]
        case .garden: [.park, .plantShop, .trail]
        case .trail: [.park, .water, .garden]
        case .water: [.trail, .park, .garden]
        case .view: [.water, .trail, .garden]
        case .beach: [.water, .swimming, .park]
        case .playground: [.park, .garden, .trail]
        case .dogPark: [.trail, .park, .water]
        case .climbing: [.swimming, .ballGames, .skating, .trail]
        case .yoga: [.dancing, .swimming, .climbing]
        case .dancing: [.liveMusic, .yoga, .skating]
        case .swimming: [.climbing, .skating, .ballGames, .water]
        case .skating: [.ballGames, .swimming, .climbing]
        case .ballGames: [.swimming, .climbing, .skating, .park]
        case .liveMusic: [.theater, .movies, .recordShop, .dancing]
        case .movies: [.theater, .liveMusic, .arcade]
        case .theater: [.movies, .liveMusic, .museum]
        case .art: [.museum, .library, .bookshop]
        case .museum: [.art, .library, .theater]
        case .library: [.bookshop, .museum, .art]
        case .bookshop: [.library, .recordShop, .art]
        case .recordShop: [.bookshop, .liveMusic, .art]
        case .plantShop: [.flowers, .garden]
        case .flowers: [.plantShop, .garden]
        case .pottery: [.art, .museum, .bookshop]
        case .arcade: [.movies, .skating, .climbing]
        case .shop: [.bookshop, .recordShop, .plantShop]
        case .market: [.bookshop, .flowers, .recordShop]
        // Somewhere to sit down together.
        case .seeingSomeone: [.coffee, .park]
        }
    }
    /// After that, what most people like.
    static let mostLiked: [Kind] = [.park, .coffee, .bakery, .bookshop]

    /// This kind as something to go out for, for somebody who didn't ask for it in words of their own. Its number is always the same, so what's learned about it lasts. Nil for a kind that nobody's sent to unasked.
    public var standIn: Want? {
        switch self {
        case .park: return Want.starters[0]
        case .coffee: return Want.starters[1]
        case .bookshop: return Want.starters[2]
        default: break
        }
        guard let (words, search) = Self.plainly[self] else { return nil }
        var number = Array(rawValue.utf8.prefix(16)); number += Array(repeating: 0, count: 16 - number.count)
        return Want(say(kept: words), isFood ? .food : .place, id: number.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }, search: search)
    }
    /// What it's called on a board, and what finds it. Every one of these finds real places in at least four of five US cities.
    static let plainly: [Kind: (words: String, search: String)] = [
        .bakery: ("a bakery", "bakery"), .tea: ("tea", "tea house"), .breakfast: ("breakfast", "breakfast"), .sandwiches: ("a sandwich", "sandwich"), .soup: ("soup", "soup"), .noodles: ("noodles", "noodles"),
        .dumplings: ("dumplings", "dumplings"), .pizza: ("pizza", "pizza"), .tacos: ("tacos", "tacos"), .burgers: ("a burger", "burger"), .sushi: ("sushi", "sushi"), .curry: ("curry", "curry"),
        .iceCream: ("ice cream", "ice cream"), .chocolate: ("chocolate", "chocolate"), .groceries: ("groceries", Lookup.groceryStore),
        .garden: ("a garden", "garden"), .trail: ("a trail", "trail"), .water: ("a look at the boats", "marina"), .climbing: ("a climbing wall", "climbing gym"), .yoga: ("a slow yoga class", "yoga studio"), .dancing: ("a dance class", "dance studio"),
        .swimming: ("a lane in the pool", "swimming pool"), .skating: ("an ice rink", "ice skating rink"), .ballGames: ("a tennis court", "tennis"), .liveMusic: ("live music", "live music venue"), .movies: ("a movie", "movie theater"),
        .theater: ("a play", "theater"), .art: ("a gallery", "art gallery"), .museum: ("a museum", "museum"), .library: ("a library", "public library"), .recordShop: ("a record shop", "record store"), .plantShop: ("a shop full of plants", "plant nursery"),
        .flowers: ("flowers", "florist"), .arcade: ("an arcade", "arcade"),
    ]
    /// All of them, for whoever wants to say what's been learned about one.
    static var standIns: [Want] { allCases.compactMap(\.standIn) }
}

extension Want {
    /// What to type into a map for one of the stand-ins. It's known, so nobody has to work it out.
    var lookup: Lookup { kind == .food ? Lookup(query: search ?? Lookup.rules(for: self).query, foodOnly: true) : Lookup.rules(for: self) }
    /// The same want once it's known what was looked for. A wish somebody had to read goes by the kind of place that was found, and so does one that only says how it should be, because nobody has checked whether that's weird or cozy. A festival is on a day, and nobody has said that today is one, so that's a market.
    func placed(by lookup: Lookup) -> Want {
        guard lookup.isGuess || isMood && !isOnePlace || Pastime.isOnADay(words), kind != .person else { return self }
        var want = self; want.search = lookup.query; if lookup.isGuess { want.means = Means(then: lookup.then, wish: means?.wish, hoped: hoped(at: lookup.query)) }
        want.words = Venue(search: lookup.query)?.words ?? theirs(lookup.query) ?? Kitchen.words(for: lookup.query) ?? SweetWalkCore.Kind.named(in: lookup.query)?.standIn?.words ?? say(kept: kind == .food ? SweetWalkCore.Kind.somethingToEat.rawValue : "somewhere to go")
        return want
    }
    /// What they'd like to eat, where all that's known of the place is that such places make it. Nil when a map has found the thing itself, and for a wish that somebody had to read.
    func hoped(at search: String) -> String? {
        guard kind == .food, means == nil || means?.hoped != nil else { return nil }
        return Kitchen.makers(of: Lookup.rules(for: after).query).contains(search) ? Gist.alone(after.words) : nil
    }
    /// "Somewhere quiet" says how it should be there, and not what it is. A place that's called something like that keeps its name.
    var isMood: Bool {
        let said = Gist.words(words).filter { !Gist.small.contains($0) && (Mood.isMood($0) || !Gist.light.contains($0)) }
        return !said.isEmpty && said.allSatisfy(Mood.isMood)
    }
    /// "Lasagna", from "mum's lasagna", when every word that found it is one of their own. A model's words are never shown to anybody.
    func theirs(_ search: String) -> String? {
        let looked = Set(Gist.words(search).map(Gist.stem))
        let own = words.split(separator: " ").map { (word: String($0), plain: Gist.words(String($0)).joined()) }.filter { !Gist.small.contains($0.plain) && !Gist.light.contains($0.plain) }.map { (word: $0.word, stem: Gist.stem(Tongue.inEnglish($0.plain))) }
        let kept = own.filter { looked.contains($0.stem) }
        guard !kept.isEmpty, Set(kept.map(\.stem)) == looked else { return nil }
        return own.count == kept.count ? words : kept.map(\.word).joined(separator: " ")
    }
    /// In their own words, if "No … within 25 minutes" can be said with those. Not with somebody's name, a place they named, a list, "the view at sunset", or a wish that somebody had to read.
    var nameable: String? {
        let first = words.lowercased().split(separator: " ").first.map(String.init) ?? ""
        return kind == .person || means != nil || Lookup.known(for: self) == nil || isOnePlace || items.count != 1 || Self.unsayable.contains(first) ? nil : words
    }
    private static let unsayable: Set = ["the", "my", "our", "your", "his", "her", "their", "that", "this", "these", "those", "somewhere", "something", "anywhere", "anything", "el", "la", "los", "las", "lo", "mi", "mis", "tu", "su", "este", "esta", "ese", "esa", "algo", "cualquier"]
    func hasSameWords(as other: Want) -> Bool { hasSameWords(as: other.words) }
    func hasSameWords(as other: String) -> Bool { words.caseInsensitiveCompare(other) == .orderedSame }
    /// The same thing to whoever reads the board: one want, two kinds of one joy, or two with the same words.
    func isSameThing(as other: Want) -> Bool { id == other.id || joy != nil && joy == other.joy || hasSameWords(as: other) }
}
