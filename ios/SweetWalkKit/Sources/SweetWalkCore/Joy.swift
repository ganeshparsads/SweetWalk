import Foundation

/// Something a person gets out for: climbing, live music, old maps. It opens into kinds of place,
/// and the kinds they take go on the list like anything else, so nothing downstream has to know about joys.
public struct Joy: Codable, Hashable, Identifiable, Sendable {
    public struct Kind: Codable, Hashable, Sendable {
        /// Finishes "I'd go out for …".
        public var words: String
        /// Finds such places on a map.
        public var search: String
        public init(_ words: String, _ search: String) { self.words = words; self.search = search }
    }
    public var id: UUID
    public var words: String
    /// Everything it opened into, taken or not.
    public var kinds: [Kind]
    /// The words as they went to the large model, if that's who found these kinds.
    public internal(set) var wish: Wish?

    /// Nil when nothing is left after tidying.
    public init?(_ words: String, _ kinds: [Kind], id: UUID = UUID()) {
        guard let tidy = Want(words, .place)?.words else { return nil }
        self.id = id; self.words = tidy; self.kinds = kinds
    }

    /// Ready to pick, in the language someone picked. What the map gets asked stays in English.
    public static var ready: [(words: String, kinds: [Kind])] { prepared.map { (say(kept: $0.words), said($0.kinds)) } }
    private static func said(_ kinds: [Kind]) -> [Kind] { kinds.map { Kind(say(kept: $0.words), $0.search) } }
    /// The ready one these words are for, in English, or else the words themselves. The rest of the app knows joys by their English names.
    static func inEnglish(_ words: String) -> String { written(for: words)?.words ?? words }
    /// Everything that was written by hand, whether there's a chip for it or a whole tile.
    static let written = prepared + anyOfIt
    private static func written(for words: String) -> (words: String, kinds: [Kind])? { written.first { Tongue.isSame(words, $0.words) } }
    /// Whether these words are what it's called, however they're typed, and in any language if it's a ready one.
    public func isCalled(_ said: String) -> Bool { Want(said, .place).map { Self.inEnglish($0.words).caseInsensitiveCompare(Self.inEnglish(words)) == .orderedSame } ?? false }
    /// One of those. Its kinds are written by hand, and each has a name of its own on the list.
    public var isReady: Bool { Self.written(for: words) != nil }
    /// Good food is something to eat, wherever it turns out to be. Everything else there is to do is done somewhere.
    public var kind: Want.Kind { Self.inEnglish(words) == Lure.food.called ? .food : .place }
    /// With kinds that lead somewhere: `docs/joys.json` says in how many of five US cities Apple's map finds each.
    /// Written by hand, so the first answer needs no waiting and no model. The words promise no more than every such place has.
    static let prepared: [(words: String, kinds: [Kind])] = [
        ("Climbing", [Kind("a climbing wall", "climbing gym"), Kind("a bouldering cave", "bouldering"), Kind("a trail to warm up on", "hiking trail")]),
        ("Yoga", [Kind("a slow yoga class", "yoga studio"), Kind("a warm room and a mat", "hot yoga"), Kind("a quiet patch of grass", "park")]),
        ("Live music", [Kind("a small stage", "live music venue"), Kind("a loud room", "concert hall"), Kind("a record shop", "record store")]),
        ("Dancing", [Kind("a dance class", "dance studio"), Kind("a room full of mirrors", "ballet"), Kind("a band to dance to", "live music venue")]),
        ("Ball games", [Kind("a tennis court", "tennis"), Kind("a soccer field", "soccer"), Kind("a few holes of golf", "golf course")]),
        ("Swimming", [Kind("a lane in the pool", "swimming pool"), Kind("an hour at the spa", "spa"), Kind("a look at the boats", "marina")]),
        ("Skating", [Kind("an ice rink", "ice skating rink"), Kind("a skate shop", "skate shop"), Kind("a long easy path", "trail")]),
        ("Art", [Kind("a gallery", "art gallery"), Kind("a wall of paintings", "art museum"), Kind("a potter's shelves", "pottery")]),
        ("Books", [Kind("a used bookshop", "used bookstore"), Kind("a library chair", "public library"), Kind("a comic shop", "comic shop")]),
        ("Gardens", [Kind("a garden in the city", "community garden"), Kind("a shop full of plants", "plant nursery"), Kind("a bunch of flowers", "florist")]),
        ("Dogs", [Kind("a dog park", "dog park"), Kind("a park they haven't sniffed yet", "park"), Kind("a trail with new smells", "hiking trail")]),
        ("Games", [Kind("a row of arcade machines", "arcade"), Kind("an escape room", "escape room"), Kind("a café table and a deck of cards", "cafe")]),
        ("Comedy", [Kind("a comedy club", "comedy club")]),
        ("Theater", [Kind("a theater", "theater")]),
        ("Museums", [Kind("a museum", "museum"), Kind("a history museum", "history museum")]),
        ("Board games", [Kind("a café table to play at", "cafe"), Kind("a big library table", "public library")]),
    ]
    /// "Any of it" on a tile at setup is one thing on the list, by the tile's own name, and it can lead to any of these. No other kind has the same words, so one never hides behind another.
    static let anyOfIt: [(words: String, kinds: [Kind])] = [
        ("Good food", [Kind("a cup of coffee", "coffee"), Kind("something from a bakery", "bakery"), Kind("a bowl of noodles", "noodles"), Kind("a scoop of ice cream", "ice cream")]),
        ("Green places", [Kind("a patch of green", "park"), Kind("a look around a garden", "garden"), Kind("a trail", "trail"), Kind("a walk by the water", "marina")]),
        ("Live shows", [Kind("a room with a stage", "live music venue"), Kind("a comedy stage", "comedy club"), Kind("a theater seat", "theater")]),
        ("Books & art", [Kind("a bookshop to browse", "bookstore"), Kind("a seat in the library", "public library"), Kind("a look around a gallery", "art gallery"), Kind("a look around a museum", "museum")]),
        ("Games & sport", [Kind("a wall to climb", "climbing gym"), Kind("a dance studio", "dance studio"), Kind("a few laps in the pool", "swimming pool"), Kind("an arcade", "arcade"), Kind("a table to play at", "cafe")]),
    ]

    // MARK: Where to go for it

    /// Where to go for something somebody typed, when nobody has to be asked. Nil is something nobody thought of, and then a model can pick from the list.
    public static func known(_ words: String) -> [Kind]? {
        guard let tidy = Want(words, .place)?.words else { return [] }
        if let joy = written(for: tidy) { return said(joy.kinds) }
        // "Dune movie" is about one film, and a board would say that it's on there.
        if Film.isNamed(in: tidy) { return nil }
        // Without who comes along first: "knitting with the dog" is knitting. With nothing else to go on, "fetch with the dog" is about the dog.
        for words in [Gist.alone(tidy), tidy] {
            if let its = Pastime.itsOwn(words) { return [its] }
            if let places = Pastime.exactly(words) { return places.map(\.kind) }
            if Lookup.isFood(Gist.first(words)) { return byItself(words) }
            if Typed.isSomeone(words) { return [Venue.cafe, .park].map(\.kind) }
            if let places = Pastime.at(words) { return places.map(\.kind) }
        }
        return nil
    }
    /// Food by what it is. It's also how files from before say something nobody thought of, with their own words for the map.
    public static func byItself(_ words: String) -> [Kind] {
        guard let want = Want.typed(Gist.alone(words), .place), let food = Want(words, .food) else { return [] }
        return [Kind(say("somewhere for \(want.words)"), Lookup.isFood(Gist.first(words)) ? Lookup.rules(for: food).query : Gist(want.words).asked)]
    }
    /// Plain rules, with nobody to ask: the places from the list that go with the mood of it, or that most people like.
    public static func rules(for words: String) -> [Kind] {
        known(words) ?? (Film.isNamed(in: words) ? [Venue.cinema.kind] : nil) ?? (Mood(in: words) ?? .anywhere).places.map(\.kind)
    }
    /// Nobody thought of these words, so whoever read them took them to mean its kinds, the likeliest first. That one is looked for, and the next ones when there's none of it.
    public var isGuess: Bool { !isReady && Self.known(words) == nil }
    /// What's on the list for it until they say otherwise.
    public var leads: [Kind] { isGuess ? Array(kinds.prefix(1)) : kinds }
    /// What's left of an answer from anywhere else: only what's on the list, once each and in the list's own words.
    public static func onTheList(_ kinds: [Kind]) -> [Kind] { Venue.picked(from: kinds.compactMap { Venue(search: $0.search)?.name }).map(\.kind) }

    /// How it goes on the list for one of its kinds. A ready one goes by the kind, "a small stage", and something typed by their own words, because that's what the sign says.
    /// Without a kind it's still being worked out.
    public func want(for kind: Kind?) -> Want? {
        guard !isReady else { return kind.flatMap { Want($0.words, self.kind, joy: id, search: $0.search) } }
        var want = Want.typed(words, .place).flatMap { Want($0.words, .place, joy: id, search: kind?.search) }
        if let kind, isGuess { want?.means = .init(then: kinds.map(\.search).filter { $0 != kind.search }, wish: wish) }
        return want
    }
}
