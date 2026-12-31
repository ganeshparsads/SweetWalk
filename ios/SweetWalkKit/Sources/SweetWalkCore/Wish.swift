import Foundation

/// What somebody typed, as it may leave the phone: in small letters, without names of people, numbers, addresses or links.
/// Typed words get into a question in no other way. `shared/note.json` has examples of what goes and what never does, and both sides are tested against them.
public struct Wish: Hashable, Sendable {
    /// What it was typed as. Somebody to see isn't in here, because a person never goes.
    public enum For: String, Codable, CaseIterable, Sendable { case joy, go, eat }
    public static let most = 48
    public let words: String

    /// Nil when it's about a person, when it's an address, or when too little is left of it to mean anything. `names` are people they know.
    public init?(_ typed: String, _ kind: Want.Kind, besides names: [String] = []) {
        guard kind != .person, !Typed.isSomeone(typed) else { return nil }
        let all = typed.replacing("\u{2019}", with: "'").precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).map(String.init)
        // Whoever comes along is cut first, and then one word at a time.
        let alone = Gist.alone(all.joined(separator: " ")).split(separator: " ").map(String.init)
        guard !Self.isAddress(alone) else { return nil }
        // "A friend" is on many lists, and that doesn't make "a" somebody's name.
        let known = Set(names.flatMap(Gist.words)).subtracting(Gist.small).subtracting(Gist.light).subtracting(Typed.people), isTitle = alone.count > 1 && alone.allSatisfy { !Self.isLowercase($0) }
        // "Maya Lopez" is somebody, and "Rock & Roll" isn't. Without a word anybody knows, it's likelier a name.
        if isTitle, !Self.anything.contains(Gist.words(alone[0]).joined()), !Self.isKnown(alone.joined(separator: " ")) { return nil }
        let own = alone.indices.filter { !Self.isPrivate(alone[$0], isFirst: $0 == 0, isTitle, known) }.map { alone[$0] }, told = own.flatMap(Self.plain)
        var kept = Self.withoutStrangers(told)
        let isCut = alone.count < all.count || own.count < alone.count || kept.count < told.count
        if isCut { while let last = kept.last, Gist.small.contains(last) { kept.removeLast() }; while let first = kept.first, Self.joins.contains(first) { kept.removeFirst() } }
        while kept.map(\.unicodeScalars.count).reduce(kept.count - 1, +) > Self.most { kept.removeLast() }
        // "Something" is all that's left of "something with Maya", and nobody can do anything with that. When it's all there was, it's still a wish.
        guard !isCut || !Gist.isVague(kept.joined(separator: " ")) else { return nil }
        self.init(plain: kept.joined(separator: " "))
    }
    /// Only if it looks the way one has to.
    init?(plain words: String) {
        let parts = words.split(separator: " ", omittingEmptySubsequences: false)
        guard words.unicodeScalars.count <= Self.most, words == words.precomposedStringWithCanonicalMapping, words.contains(where: \.isLetter),
              parts.allSatisfy({ !$0.isEmpty && $0.unicodeScalars.allSatisfy(Self.isPlain) }) else { return nil }
        self.words = words
    }

    // MARK: What may go

    private static func isPlain(_ c: Unicode.Scalar) -> Bool {
        switch c.properties.generalCategory { case .lowercaseLetter, .otherLetter, .nonspacingMark, .spacingMark, .enclosingMark: true; default: "'&-".unicodeScalars.contains(c) }
    }
    /// "Arts/crafts" is two words, and what isn't a letter goes.
    private static func plain(_ word: String) -> [String] {
        word.lowercased().precomposedStringWithCanonicalMapping.unicodeScalars.split { !isPlain($0) }.map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "'-")) }.filter { !$0.isEmpty }
    }
    private static func isLowercase(_ word: String) -> Bool { word.first { $0.isLetter }?.isLowercase == true }
    /// A number, a link, a mail address, or somebody's name.
    private static func isPrivate(_ word: String, isFirst: Bool, _ isTitle: Bool, _ names: Set<String>) -> Bool {
        if word.contains(where: \.isNumber) || word.contains("@") || word.contains("//") || word.lowercased().hasPrefix("www.") || word.contains(#/\p{L}\.\p{L}{2,}/#) { return true }
        let own = word.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?()\"\u{201C}\u{201D}")), isTheirs = own.hasSuffix("'s") || own.hasSuffix("s'"), base = Gist.words(isTheirs ? String(own.prefix { $0 != "'" }) : own).joined()
        if names.contains(base) || names.contains(Gist.words(own).joined()) { return true }
        // "Mum's lasagna" says whose, and "Maya's" says who.
        if isTheirs { return !Typed.people.contains(base) && !whose.contains(base) }
        // Keyboards start everything with a capital. Any other one is there for a reason.
        return !isFirst && !isTitle && !isLowercase(word) && word.contains(where: \.isLetter) && !proper.contains(base) && base != "i"
    }
    /// What nobody has heard of behind "with", "at" or "for" can be a person or somewhere they go, and what's before it is enough. "Something for the soul" stays whole, because it says nothing without that, and "something for maya" doesn't.
    private static func withoutStrangers(_ words: [String]) -> [String] {
        guard let i = words.indices.dropFirst().first(where: { behind.contains(words[$0]) }), i + 1 < words.count, !isKnown(words[(i + 1)...].joined(separator: " ")) else { return words }
        let start = Array(words[..<i]), isSomebody = ["with", "con"].contains(words[i]) || i + 2 == words.count
        return isSomebody || !Gist.isVague(start.joined(separator: " ")) ? start : words
    }
    /// Whether anything in it is something the app has a word for.
    private static func isKnown(_ words: String) -> Bool { Kind.named(in: words) != nil || Pastime.at(words) != nil || Venue(called: words) != nil || Mood(in: words) != nil || Typed.guess(words.lowercased()).map { $0 != .person } == true }
    private static func isAddress(_ words: [String]) -> Bool {
        let hasNumber = words.contains { $0.contains(where: \.isNumber) }, plain = words.map { Gist.words($0).joined() }
        guard let i = plain.indices.last(where: { streets.contains(plain[$0]) || lanes.contains(plain[$0]) || hasNumber && ways.contains(plain[$0]) }) else { return false }
        // Spanish says the street first: "Calle Luna".
        if ["calle", "avenida"].contains(plain[i]) { return i + 1 < plain.count && !Gist.isVague(plain[i + 1]) }
        guard i > 0 else { return false }
        return hasNumber || i == plain.count - 1 && !Gist.isVague(plain[i - 1]) && (streets.contains(plain[i]) || !isLowercase(words[i]))
    }
    private static let streets: Set<String> = ["street", "avenue", "boulevard", "calle", "avenida"], lanes: Set<String> = ["st", "ave", "blvd", "road", "rd", "lane", "drive", "dr"], ways: Set<String> = ["court", "place", "way", "terrace", "square"]
    private static let anything: Set<String> = ["something", "anything", "somewhere", "anywhere", "algo"]
    private static let behind: Set<String> = ["with", "con", "at", "for", "para", "near", "by", "from", "around"], joins: Set<String> = ["and", "or", "with", "for", "of", "at", "y", "o", "con", "para", "de"]
    /// "It's" and "world's best" aren't anybody's name.
    private static let whose: Set<String> = ["it", "that", "what", "there", "here", "let", "he", "she", "who", "where", "how", "world", "today", "tonight", "men", "women", "children", "kid", "farmer", "valentine", "baker", "shepherd", "season", "nature", "town", "city"]
    /// A capital that doesn't make it a name of a person: kitchens, languages, days and the like.
    static let proper: Set<String> = kitchens.union(["english", "spanish", "portuguese", "german", "russian", "arabic", "latin", "hebrew", "swahili", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december",
        "christmas", "easter", "halloween", "hanukkah", "ramadan", "diwali", "thanksgiving", "carnival", "lego", "tv", "bbq", "dj", "diy", "yoga", "tai", "chi", "zen", "victorian", "gothic", "baroque", "roman", "african", "american", "european", "asian", "irish", "scottish", "british"])
    /// Food goes by these. "Thai food" is as clear as noodles are.
    static let kitchens: Set<String> = ["african", "american", "asian", "brazilian", "british", "cajun", "cantonese", "caribbean", "chinese", "colombian", "creole", "cuban", "ethiopian", "filipino", "french", "georgian", "german", "greek", "hawaiian", "indian", "indonesian", "iranian", "irish", "israeli", "italian", "jamaican", "japanese", "korean", "kosher", "halal",
        "lebanese", "malaysian", "mediterranean", "mexican", "moroccan", "nepalese", "nepali", "nigerian", "pakistani", "persian", "peruvian", "polish", "portuguese", "russian", "salvadoran", "sicilian", "sichuan", "szechuan", "spanish", "syrian", "taiwanese", "thai", "tibetan", "turkish", "ukrainian", "venezuelan", "vietnamese", "vegan", "vegetarian", "southern", "soul", "street", "fast", "sea",
        "mexicana", "italiana", "china", "japonesa", "tailandesa", "peruana", "cubana", "india", "griega", "francesa", "coreana", "vietnamita", "vegana", "vegetariana"]
}

extension Wish: Codable {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        guard let wish = Self(plain: try c.decode(String.self)) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not a wish") }
        self = wish
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(words) }
}

/// What the large model takes a wish to mean: kinds of place from the list, and for food what to type into a map. Anything else in its answer is dropped, so it can't say a word of its own.
public struct Meaning: Codable, Equatable, Sendable {
    public var places: [Venue], food: [String]
    /// As many as are worth trying. What it says after that is mostly there to fill the list.
    public static let most = 3
    public init(places: [Venue], food: [String] = []) {
        self.places = Array(places.reduce(into: [Venue]()) { if !$0.contains($1) { $0.append($1) } }.prefix(Self.most))
        self.food = Array(food.filter(Self.isSearch).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(Self.most))
    }
    private enum Keys: String, CodingKey { case places, food }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(places: try c.decode([String].self, forKey: .places).compactMap(Venue.init(search:)), food: (try? c.decode([String].self, forKey: .food)) ?? [])
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.container(keyedBy: Keys.self); try c.encode(places.map(\.search), forKey: .places); try c.encode(food, forKey: .food) }
    /// Up to three short words in small letters, and nothing but letters, spaces and hyphens. It's only ever typed into a map, and nobody gets to read it.
    static func isSearch(_ words: String) -> Bool { words.count <= 30 && words.wholeMatch(of: #/[a-z]+(?:-[a-z]+)*(?: [a-z]+(?:-[a-z]+)*){0,2}/#) != nil }
    /// What to type into a map for it, best first. Something to eat is looked for by what it is, and then by who might have it.
    func searches(for kind: Wish.For) -> [String] {
        let all = (kind == .eat ? food + places.filter(\.isFood).map(\.search) : places.map(\.search))
        return Array(all.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(Self.most))
    }
}
