import Foundation

/// Something a person would walk for, in their own words.
public struct Want: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case food, person, place }
    public var id: UUID
    public var words: String
    public var kind: Kind
    /// The joy it's a kind of, if it came from one.
    public var joy: UUID?
    /// What to type into a map, when that's already known.
    public var search: String?
    /// What somebody took their words to mean, when a map wouldn't know them.
    public internal(set) var means: Means?
    /// What they typed to come after it: "an ice cream", from "a park and then an ice cream". It isn't looked for yet, and a card says so.
    public var later: String?
    /// How a wish was read: "something weird" as an antique shop, or else a museum.
    public struct Means: Codable, Hashable, Sendable {
        /// What to try next when there's none of the first near, or none that's open.
        public var then: [String]
        /// The words as they went to the large model, if that's who read them. Only these go out again when it puts places in order.
        public var wish: Wish?
        /// What they'd like to eat, when this is only somewhere that makes it as a rule. Nobody has said that it's there.
        public var hoped: String?
        public init(then: [String], wish: Wish? = nil, hoped: String? = nil) { self.then = then; self.wish = wish; self.hoped = hoped }
    }

    /// What they're after there, however the place was found.
    var after: Want { means?.hoped.flatMap { Want($0, .food) } ?? self }

    /// Returns nil when nothing is left after tidying.
    public init?(_ words: String, _ kind: Kind, id: UUID = UUID(), joy: UUID? = nil, search: String? = nil) {
        guard let tidy = Self.tidy(words) else { return nil }
        self.id = id; self.words = Self.short(tidy); self.kind = kind; self.joy = joy; self.search = search
    }

    /// On one line, with one space between words and no mark at either end. Nil when there's nothing to read in it.
    static func tidy(_ words: String) -> String? {
        let tidy = words.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .,;:!?"))
        return tidy.contains { $0.isLetter || $0.isNumber } ? tidy : nil
    }

    /// "A park and then an ice cream" is two things, one after the other. Nil for one thing, which "now and then" is too.
    public static func inTurn(_ words: String) -> (first: String, later: String)? {
        let all = words.split(whereSeparator: \.isWhitespace).map(String.init), plain = all.map { Gist.words($0).joined() }
        // "Después de" says what comes before.
        guard let i = plain.indices.first(where: { $0 > 0 && $0 + 1 < all.count && ["then", "luego", "despues"].contains(plain[$0]) && !["de", "del"].contains(plain[$0 + 1]) }) else { return nil }
        let end = ["and", "y"].contains(plain[i - 1]) ? i - 1 : i
        guard let first = tidy(all[..<end].joined(separator: " ")), let later = tidy(all[(i + 1)...].joined(separator: " ")), !["now", "every now"].contains(first.lowercased()) else { return nil }
        return (first, later)
    }
    /// Whether a board has no room for all of it. The field says so while they type, because nobody's words are cut off without a word.
    public static func isTooLong(_ words: String) -> Bool { (inTurn(words).map { [$0.first, $0.later] } ?? [words]).contains { (tidy($0)?.count ?? 0) > most } }

    /// How many characters a board has room for.
    public static let most = 48
    /// As much of what somebody typed as there's room for. It ends where a word does, and a list where one of its things does. The small words that led up to what's gone go too, so nothing ends on "with the".
    /// Only one word that's longer than all the room by itself is cut off.
    static func short(_ words: String, most: Int = Want.most) -> String {
        guard words.count > most else { return words }
        let first = words.split(separator: ",").first ?? "", between = first.count <= most && first.count < words.count ? "," : " "
        var short = ""
        for part in words.split(separator: Character(between)) {
            let longer = short.isEmpty ? String(part) : short + between + part
            if longer.count > most { break }
            short = longer
        }
        if short.isEmpty { return String(words.prefix(most)) }
        while let space = short.lastIndex(of: " "), leadsOn.contains(short[short.index(after: space)...].lowercased()) { short = String(short[..<space]) }
        return short.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:!?"))
    }
    private static let leadsOn = Gist.small.union(["without", "sin"])

    /// From a text field. Keyboards start everything with a capital, which looks wrong in the middle of a sentence. Names keep theirs.
    public static func typed(_ words: String, _ kind: Kind) -> Want? {
        if kind != .person, let turn = inTurn(words) { var want = typed(turn.first, kind); want?.later = turn.later; return want }
        guard var want = Want(words, kind) else { return nil }
        let capitals = want.words.filter(\.isUppercase).count
        if kind != .person, capitals == 1, want.words.first?.isUppercase == true { want.words = want.words.lowercasedFirst }
        return want
    }

    /// These happen at a time the sun picks, so the walk has to be timed by it.
    /// A place of that name isn't one: the "Sunset Diner" is open for lunch.
    public var isSunset: Bool { search != words && (words.localizedCaseInsensitiveContains("sunset") || words.localizedCaseInsensitiveContains("atardecer")) }

    /// Good for most people and found in most places, for when someone's own list is short.
    public static var starters: [Want] { [("a park", .place, 1), ("good coffee", .food, 2), ("a bookshop", .place, 3)].map { words, kind, n in
        Want(say(kept: words), kind, id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, n)))!
    } }

    /// "lemons, basil, pasta" is three things on one sign.
    public var items: [String] { Self.items(in: words) }
    public static func items(in words: String) -> [String] { words.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
}

/// What to type into a map to find it.
public struct Lookup: Codable, Hashable, Sendable {
    public var query: String
    public var newOnly: Bool
    /// Only shops and restaurants will do.
    public var foodOnly: Bool
    /// They typed a name, like "the Grotto". They know what they mean, so the map's first answer will do.
    public var isNamed: Bool
    /// What else would do, best first, for when there's none of it near or none that's open.
    public var then: [String]
    /// Somebody took their words to mean this. It isn't what they typed, so a board says what kind of place it is and not that it's that.
    public var isGuess: Bool
    public init(query: String, newOnly: Bool = false, foodOnly: Bool = false, isNamed: Bool = false, then: [String] = [], isGuess: Bool = false) {
        self.query = query; self.newOnly = newOnly; self.foodOnly = foodOnly; self.isNamed = isNamed; self.then = then; self.isGuess = isGuess
    }
    /// The same for the next thing to try, which is never quite what they typed. Nil when that was all.
    var next: Lookup? { then.first.map { Lookup(query: $0, newOnly: newOnly, foodOnly: foodOnly, then: Array(then.dropFirst()), isGuess: true) } }
    /// The same, beginning with what it has led to before. What would have come first is what else would do. It's as it was when it can't lead there.
    func beginning(with query: String?) -> Lookup {
        let all = [self.query] + then; guard let i = all.firstIndex(where: { $0 == query }), i > 0 else { return self }
        return Lookup(query: all[i], newOnly: newOnly, foodOnly: foodOnly, then: Array(all[(i + 1)...] + all[..<i]), isGuess: true)
    }
    /// The part the map needs to know. Wants that share it share one request.
    public var search: Lookup { Lookup(query: query, foodOnly: foodOnly, isNamed: isNamed) }
    /// What groceries are looked for as. Restaurants won't do for these.
    public static let groceryStore = "grocery store"
    /// A capital that isn't the first letter, which the keyboard puts there, and isn't an "I".
    static func isName(_ words: String) -> Bool {
        words.dropFirst().split { !($0.isLetter || $0 == "'" || $0 == "’") }.contains { $0.contains(where: \.isUppercase) && $0 != "I" && !$0.hasPrefix("I'") && !$0.hasPrefix("I’") }
    }

    private static let groceries: Set<String> = ["lemon", "lime", "basil", "pasta", "spaghetti", "tomato", "onion", "garlic", "milk", "egg", "butter", "bread", "cheese", "parmesan", "olive", "oil",
        "rice", "flour", "sugar", "salt", "pepper", "apple", "banana", "orange", "avocado", "potato", "carrot", "spinach", "kale", "lettuce", "cucumber", "mushroom", "ginger", "herb", "parsley",
        "cilantro", "coriander", "mint", "rosemary", "thyme", "yogurt", "cream", "chicken", "tofu", "bean", "lentil", "chickpea", "strawberry", "strawberries", "blueberry", "blueberries", "berries", "grape", "peach", "pear", "plum",
        "corn", "broccoli", "zucchini", "aubergine", "eggplant", "oat", "cereal", "groceries", "vegetable", "fruit", "tomatoes", "potatoes"]
    private static let baked: Set<String> = ["bread", "sourdough", "baguette", "bagel", "croissant", "pastry", "pastries", "cake"]
    private static let filler: Set<String> = ["a", "an", "the", "some", "any", "my", "that", "this", "good", "best", "great", "nice", "fresh", "really", "i", "i've", "ive", "never", "seen", "been", "to", "new", "haven't", "havent", "somewhere", "something", "with", "of", "for", "bunch",
        "bowl", "cup", "mug", "plate", "slice", "glass", "pint", "piece", "bite", "scoop", "eat", "eating", "drink", "drinking", "comer", "beber", "tomar"]
    /// A coffee shop is about the coffee.
    private static let sellers: Set<String> = ["shop", "store", "bar", "house", "joint", "stand", "room", "parlor", "truck", "cart", "stall"]
    /// What nobody has to ask a map for in these words, because the map would show shops that are called that.
    private static let views: Set<String> = ["sunset", "sunrise", "view", "views"]
    /// Somebody who says where means it, so these are asked for by name, whatever the table has for people who like them. The sign would promise a lake and lead to a marina.
    private static let byName: Set<String> = Set(["river", "lake", "pond", "creek", "canal", "beach", "harbor", "dock", "pier", "hill", "mountain", "valley", "forest", "woods", "garden", "sauna", "shop"].map(Gist.stem))
    /// Nobody calls a beach the sea.
    private static let sea: Set<String> = ["sea", "ocean"]

    private static func singular(_ w: String) -> String { w.hasSuffix("s") && w.count > 3 ? String(w.dropLast()) : w }
    private static func plain(_ words: String) -> [String] { words.lowercased().split(whereSeparator: { !($0.isLetter || $0 == "'" || $0 == "’") }).map { $0.replacingOccurrences(of: "’", with: "'") } }
    private static func told(_ words: [String]) -> [String] { words.filter { !filler.contains($0) && !(Tongue.current == .spanish && Tongue.filler.contains($0)) } }

    /// Whether it's something to eat or drink. What comes last says what it is: coffee table books are books, and in Spanish it's what comes first.
    static func isFood(_ words: String) -> Bool {
        var said = plain(words).filter { !Gist.isVague($0) }.flatMap { Tongue.inEnglish($0).split(separator: " ").map(String.init) }
        while said.count > 1, sellers.contains(singular(said.last!)) { said.removeLast() }
        guard let head = Tongue.current == .spanish ? said.first : said.last else { return false }
        func isFood(_ words: String) -> Bool { Kind.named(in: words)?.isFood == true }
        if [head, singular(head)].contains(where: groceries.contains) || isFood(head) { return true }
        // Dogs aren't food, and hot dogs are.
        if Tongue.current != .spanish, said.count > 1, isFood(said.suffix(2).joined(separator: " ")), !isFood(said[said.count - 2]) { return true }
        return isFood(words) && Pastime.exactly(head) == nil
    }

    /// Plain rules. Nobody has to be asked for these, and a phone that can't ask anybody has nothing else.
    public static func rules(for want: Want) -> Lookup { known(for: want) ?? guess(for: want) }

    /// What to ask a map for this, when that's certain. Nil when it's a mood, or a word nobody thought of, and then a model says what kind of place that means.
    public static func known(for want: Want) -> Lookup? {
        if let search = want.search { return Lookup(query: search, newOnly: want.means != nil && asTyped(want).newOnly, foodOnly: want.kind == .food, then: want.means?.then ?? (want.kind == .food ? Kitchen.makers(of: search) : []), isGuess: want.means != nil) }
        // Something to do that hasn't been opened yet.
        if want.joy != nil { return Joy.known(want.words)?.first.map { Lookup(query: $0.search) } }
        var new = asTyped(want); if want.kind == .food { new.then = Kitchen.makers(of: new.query) }
        if let ready = Typed.prepared.first(where: { $0.typed.kind == want.kind && $0.search != nil && Tongue.isSame(want.words, $0.words) }) { return Lookup(query: ready.search!, newOnly: new.newOnly, foodOnly: new.foodOnly, then: want.kind == .food ? Kitchen.makers(of: ready.search!) : []) }
        switch want.kind {
        case .person: return Lookup(query: Gist.words(want.words).contains(where: Typed.kids.contains) ? Venue.playground.search : Venue.park.search)
        case .food: return isClear(new.query) ? new : nil
        case .place:
            // It's never looked for by its name, or "the new Dune" would lead to a bar called Dune.
            if Film.isNamed(in: want.words) { return nil }
            let every = plain(want.words).map(Tongue.inEnglish)
            // "Somewhere I've never been" is a promise the phone can keep by itself.
            if new.isNamed || every.contains(where: views.contains) || new.newOnly && told(every).isEmpty { return new }
            let about = Gist.first(want.words), said = new.query.split(separator: " ").map { Gist.stem(String($0)) }
            if said.contains(where: sea.contains) { return Lookup(query: "beach", newOnly: new.newOnly) }
            if let place = Venue(called: want.words) ?? Venue(called: about) ?? (said.contains(where: byName.contains) ? nil : Pastime.exactly(about)?.first) { return Lookup(query: place.search, newOnly: new.newOnly) }
            if let its = Pastime.itsOwn(about) { return Lookup(query: its.search, newOnly: new.newOnly) }
            // A zoo is a zoo, and a climbing wall is for climbing. A "haunted castle" could be anything.
            if let (kind, rest) = Kind.match(in: new.query), !kind.isFood, rest.isEmpty { return new }
            return !Gist.isVague(want.words) && new.query.split(separator: " ").allSatisfy { byName.contains(Gist.stem(String($0))) || Typed.isOnMaps(String($0)) } ? new : nil
        }
    }
    /// Noodles are noodles, and "Thai food" says enough. "Late dinner" and "weird food" don't.
    private static func isClear(_ food: String) -> Bool {
        guard let (kind, rest) = Kind.match(in: food), kind.isFood else { return false }
        return kind != .somethingToEat || rest.allSatisfy { Wish.kitchens.contains($0) || groceries.contains($0) || groceries.contains(singular($0)) }
    }
    /// With nobody to ask. A thing goes on the map in their words, because it could well be called that there. How something is never does: that's what the small table is for, and after it what most people like.
    private static func guess(for want: Want) -> Lookup {
        if want.kind == .place, Film.isNamed(in: want.words) { return Lookup(query: Venue.cinema.search, isGuess: true) }
        let typed = asTyped(want), mood = Mood(in: want.words) ?? .anywhere, isFood = want.kind == .food
        let things = Gist.isVague(want.words) ? [] : typed.query.split(separator: " ").map(String.init).filter { !Mood.isMood($0) && !Gist.light.contains($0) }
        var all = isFood ? mood.food : mood.places.map(\.search)
        if isFood {
            // "Something liminal" isn't a dish, and nothing beside "dinner" is one.
            let isDish = !things.allSatisfy(Mood.soundsLikeOne) && things.count <= 3 && !things.contains { Kind.named(in: $0) == .somethingToEat } && !Gist.words(want.words).contains(where: ["something", "anything", "algo"].contains)
            if isDish { all = [things.joined(separator: " ")] + Mood.anywhere.food }
        } else if let head = Tongue.current == .spanish ? things.first : things.last, Typed.isOnMaps(head), things.count > 1 || !sellers.contains(head) {
            all = [things.joined(separator: " "), head] + all
        }
        all = all.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        return Lookup(query: all[0], newOnly: typed.newOnly, foodOnly: isFood, then: Array(all.dropFirst().prefix(Meaning.most - 1)), isGuess: true)
    }

    /// The words themselves, without what a map has no use for.
    static func asTyped(_ want: Want) -> Lookup {
        // Who comes along stays out of it, unless that's part of a name.
        let alone = Gist.alone(want.words), isNamed = want.kind == .place && isName(alone), first = isNamed ? alone : Gist.first(want.words)
        // A name stays the way it's written. Everything else is looked for in English, which is what these rules know.
        func english(_ words: String) -> [String] { plain(words).map { isNamed ? $0 : Tongue.inEnglish($0) } }
        let every = english(want.words), words = english(first), newOnly = ["never", "new", "haven't", "havent"].contains(where: every.contains)
        // Maps don't know views. The open places they do know are the ones that have them.
        if want.kind == .place, !isNamed, every.contains(where: views.contains) { return Lookup(query: Venue.park.search, newOnly: newOnly) }
        let kept = told(words), gist = Gist(first)
        guard want.kind == .food else { return Lookup(query: want.kind == .person || kept.isEmpty || !isNamed && gist.isVague ? Venue.park.search : isNamed ? kept.joined(separator: " ") : gist.asked, newOnly: newOnly, isNamed: isNamed) }
        func all(_ known: Set<String>) -> Bool { kept.allSatisfy { known.contains($0) || known.contains(singular($0)) || $0 == "and" } }
        // Lemons come from a shop. Pasta with somebody doesn't.
        let firm = kept.filter { !Gist.light.contains($0) }
        // Not every bakery has bagels, and many a place for bagels says so.
        // "Weird tacos" are tacos to a map. A hot dog without the first word is something else.
        let things = firm.filter { !Mood.isMood($0) }, isSame = !things.isEmpty && Kind.named(in: things.joined(separator: " ")) == Kind.named(in: firm.joined(separator: " "))
        let query = kept.isEmpty ? want.words : all(["bagel"]) ? "bagels" : all(baked) ? Venue.bakery.search : all(groceries) && alone == want.words ? groceryStore : (firm.isEmpty ? kept : isSame ? things : firm).joined(separator: " ")
        return Lookup(query: query, newOnly: newOnly, foodOnly: true)
    }
}
