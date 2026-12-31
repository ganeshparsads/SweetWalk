import Foundation

/// Whether a place goes with what was asked. A map would rather answer with something than with nothing: ask for a dog park
/// where there isn't one and you get a hot dog restaurant. Nobody should be sent there.
/// The words are in `shared/places.json`. It's held to the cases at the end of it.
public struct Fit: Decodable, Sendable {
    private let kinds: [String: [String]], errands, loose, types: Set<String>, families: [(kinds: Set<String>, words: Set<String>)]
    private let alike: [String: Int], means: [(from: String, to: String)], soundsLikeIt, offices: [String]
    private let always, usually, unless, marked, enough, some, noMovies: Set<String>, chains: [String]

    private struct File: Decodable {
        struct Family: Decodable { var kinds, words: String }
        struct Groceries: Decodable { var always, usually, unless: String, chains: [String] }
        struct ForSome: Decodable { var words, movies: String }
        var groceries: Groceries, forSome: ForSome
        var kinds: [String: String], errands, loose, types, marked, enough: String, families: [Family], alike: [String], means: [String: String], soundsLikeIt: [String], offices: String
        enum CodingKeys: String, CodingKey { case groceries, marked, enough, kinds, errands, loose, types, families, alike, means, soundsLikeIt = "sounds like it", offices, forSome = "for some" }
    }
    public init(from decoder: any Decoder) throws {
        let file = try File(from: decoder)
        func list(_ words: String) -> [String] { words.split(separator: " ").map(String.init) }
        kinds = file.kinds.mapValues(list); errands = Set(list(file.errands)); loose = Set(list(file.loose)); types = Set(list(file.types))
        families = file.families.map { (Set(list($0.kinds)), Set(list($0.words))) }
        alike = Dictionary(file.alike.enumerated().flatMap { i, group in list(group).map { (Self.stem($0), i) } }) { $1 }
        means = file.means.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        soundsLikeIt = file.soundsLikeIt; offices = list(file.offices); marked = Set(list(file.marked)); enough = Set(list(file.enough)); some = Set(list(file.forSome.words)); noMovies = Set(list(file.forSome.movies))
        always = Set(list(file.groceries.always)); usually = Set(list(file.groceries.usually)); unless = Set(list(file.groceries.unless)); chains = file.groceries.chains.map(Self.bare)
    }

    private static func plainLetters(_ c: Unicode.Scalar) -> Bool { ("a"..."z").contains(c) || ("0"..."9").contains(c) }
    /// Lowercase, without accents.
    private static func low(_ text: String) -> String.UnicodeScalarView { text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { ![.nonspacingMark, .spacingMark, .enclosingMark].contains($0.properties.generalCategory) } }
    /// Only what has two letters or more.
    static func words(_ text: String) -> [String] { low(text).split { !plainLetters($0) }.map(String.init).filter { $0.count > 1 } }
    /// "H-E-B" is "heb".
    private static func bare(_ text: String) -> String { String(low(text).filter(plainLetters)) }
    private static func stem(_ word: String) -> String {
        for end in word.count > 4 ? ["ies", "es", "s", "y"] : ["s"] where word.hasSuffix(end) { return String(word.dropLast(end.count)) }
        return word
    }
    private static func joined(_ words: [String]) -> String { " \(words.joined(separator: " ")) " }
    private func plain(_ text: String) -> [String] {
        means.reduce(Self.joined(Self.words(text))) { $0.replacing(" \($1.from) ", with: " \($1.to) ") }.split(separator: " ").map(String.init)
    }
    private func same(_ a: String, _ b: String) -> Bool {
        let a = Self.stem(a), b = Self.stem(b)
        return a == b || (alike[a] != nil && alike[a] == alike[b])
    }
    /// "YOGAnnex" is about yoga. A word for a whole kind of place needs a longer start, or "Parker's" would be a park.
    private func begins(_ name: String, _ word: String) -> Bool {
        let a = name.hasSuffix("s") ? String(name.dropLast()) : name, b = word.hasSuffix("s") ? String(word.dropLast()) : word
        return min(a.count, b.count) >= (types.contains(word) || families.contains { $0.words.contains(word) } ? 5 : 4) && (a.hasPrefix(b) || b.hasPrefix(a))
    }

    /// `kind` is Apple's name for what the place is, without its "MKPOICategory". Nil when the map doesn't say.
    public func goes(_ asked: String, _ name: String, _ kind: String?) -> Bool {
        let kind = kind ?? "", all = plain(asked), exact = all.filter { !loose.contains($0) }, own = exact.filter { !types.contains($0) }
        let called = plain(name), whole = Self.joined(called)
        func byKind(_ word: String) -> Bool { kinds[kind]?.contains { same($0, word) } ?? false }
        if soundsLikeIt.contains(where: { whole.contains(" \($0) ") }) { return false }
        // For an errand every word has to be about it, or "trains class" leads to the station.
        if errands.contains(kind) { return all.contains(where: byKind) && all.allSatisfy { word in byKind(word) || called.contains { same($0, word) } } }
        if all.count > 1, whole.contains(Self.joined(all)) { return true }
        // Offices are often on the map without a kind: "River View Apartments".
        if kind.isEmpty, called.contains(where: { word in offices.contains { same(word, $0) } }) { return false }
        // The map marks its parks. When it doesn't say that something is one, "Elm Park Building" is an address.
        if kind.isEmpty, own.isEmpty, exact.contains(where: marked.contains) { return false }
        // The map leaves most galleries without a kind, and few of them have "art" in their name.
        if kind.isEmpty, exact.contains(where: { word in enough.contains(word) && called.contains { same($0, word) } }) { return true }
        func byName(_ word: String) -> Bool {
            called.contains { same($0, word) || begins($0, word) } && families.allSatisfy { !$0.words.contains(word) || kind.isEmpty || $0.kinds.contains(kind) }
        }
        // "Dog park" says what kind of place it is, so a shop with a dog in its name isn't one.
        let type = exact.filter(types.contains)
        if !kind.isEmpty, !type.isEmpty, !exact.contains(where: byKind), !type.contains(where: { word in byName(word) && families.contains { $0.words.contains(word) } }) { return false }
        return [own, exact, all].first { !$0.isEmpty }?.contains { byKind($0) || byName($0) } ?? false
    }
    /// Whether a shop the map calls a food market would have lemons.
    public func sellsGroceries(_ name: String) -> Bool {
        let called = Self.words(name), bare = Self.bare(name)
        if chains.contains(bare) || called.contains(where: always.contains) { return true }
        if called.contains(where: unless.contains) { return false }
        return called.contains { usually.contains($0) || $0.hasSuffix("market") } || chains.contains { $0.count > 5 && bare.hasPrefix($0) }
    }
    /// Whether anybody can just walk in, as far as a name tells. A law library is for lawyers, unless that's what was asked for.
    /// Nor does a film festival have a door of its own, though the map has it down as a movie theater.
    public func isForAnybody(_ asked: String, _ name: String) -> Bool {
        let own = Self.words(asked), isMovie = own.contains("movie")
        return !Self.words(name).contains { word in (some.contains(word) || isMovie && noMovies.contains(word)) && !own.contains { same($0, word) } }
    }
    /// Which of the places a search found are worth keeping, by their number. One for members or a profession is only worth it where there's no other.
    public func keep(_ search: Lookup, _ found: [(name: String, kind: String?)]) -> [Int] {
        if search.query == Lookup.groceryStore { return found.indices.filter { sellsGroceries(found[$0].name) } }
        // Apple's map knows food well once it's told that only food will do. "E-Tang" does have dumplings.
        if search.foodOnly { return Array(found.indices) }
        let kept = found.indices.filter { goes(search.query, found[$0].name, found[$0].kind) }
        if kept.isEmpty, search.isNamed { return Array(found.indices.prefix(1)) }
        let open = kept.filter { isForAnybody(search.query, found[$0].name) }; return open.isEmpty ? kept : open
    }
}
